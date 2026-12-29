import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:audioplayers/audioplayers.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_strings.dart';
import '../utils/date_formatter.dart';
import '../widgets/micro_weather_icon.dart';
import 'app_log.dart';
import 'china_city_codes.dart';
import 'privacy_consent_service.dart';
import 'weather_service.dart';
/// 语音播报服务（支持 8 国语言）：
///
/// - 优先使用设备本地 `flutter_tts` 引擎，自动选择目标语言的女声；
/// - 当系统缺少目标语言语音包（如中文 ROM 切换到英/日/韩/西/法/德）时，
///   自动通过免密钥在线 TTS 接口合成 MP3，写入应用缓存后用 `audioplayers` 播放，
///   重复语句可直接读缓存，离线或失败时优雅回退到本地 TTS；
/// - 在线合成的取源顺序随位置变化：判定在境外且谷歌连得上时优先谷歌，
///   否则走百度 → 有道（两家都在国内）；
/// - 非中文播报自动将常见中文城市名转换为国际名称/无后缀名称，避免中英混读。
class VoiceService {
  final FlutterTts _tts = FlutterTts();
  AudioPlayer? _audioPlayer;
  bool _initialized = false;
  String _activeLanguage = '';
  bool _activeRemoteFallback = false;
  Directory? _synthCacheDir;
  Future<bool> _speechQueue = Future<bool>.value(true);

  /// 常见中国城市中文名 → 国际拼写映射（避免外语播报混入中文城市名）。
  static const Map<String, String> _zhCityToRoman = <String, String>{
    '北京': 'Beijing',
    '上海': 'Shanghai',
    '天津': 'Tianjin',
    '重庆': 'Chongqing',
    '广州': 'Guangzhou',
    '深圳': 'Shenzhen',
    '东莞': 'Dongguan',
    '佛山': 'Foshan',
    '珠海': 'Zhuhai',
    '惠州': 'Huizhou',
    '中山': 'Zhongshan',
    '汕头': 'Shantou',
    '成都': 'Chengdu',
    '杭州': 'Hangzhou',
    '南京': 'Nanjing',
    '苏州': 'Suzhou',
    '无锡': 'Wuxi',
    '宁波': 'Ningbo',
    '温州': 'Wenzhou',
    '武汉': 'Wuhan',
    '长沙': 'Changsha',
    '西安': 'Xi\'an',
    '郑州': 'Zhengzhou',
    '济南': 'Jinan',
    '青岛': 'Qingdao',
    '沈阳': 'Shenyang',
    '大连': 'Dalian',
    '哈尔滨': 'Harbin',
    '长春': 'Changchun',
    '福州': 'Fuzhou',
    '厦门': 'Xiamen',
    '合肥': 'Hefei',
    '南昌': 'Nanchang',
    '南宁': 'Nanning',
    '海口': 'Haikou',
    '三亚': 'Sanya',
    '昆明': 'Kunming',
    '贵阳': 'Guiyang',
    '拉萨': 'Lhasa',
    '兰州': 'Lanzhou',
    '银川': 'Yinchuan',
    '西宁': 'Xining',
    '乌鲁木齐': 'Urumqi',
    '太原': 'Taiyuan',
    '石家庄': 'Shijiazhuang',
    '呼和浩特': 'Hohhot',
    '香港': 'Hong Kong',
    '澳门': 'Macau',
    '台北': 'Taipei',
    '高雄': 'Kaohsiung',
    '台中': 'Taichung',
  };

  /// 界面语言码 → TTS 语言标签。
  static String _ttsTag(String code) {
    switch (AppStrings.normalize(code)) {
      case 'zh_hant':
        return 'zh-TW';
      case 'zh':
        return 'zh-CN';
      case 'en':
        return 'en-US';
      case 'ja':
        return 'ja-JP';
      case 'ko':
        return 'ko-KR';
      case 'es':
        return 'es-ES';
      case 'fr':
        return 'fr-FR';
      case 'de':
        return 'de-DE';
      default:
        return 'zh-CN';
    }
  }

  /// 为非中文播报转换城市名（如「深圳市」→「Shenzhen」）。
  static String localizeCityForSpeech(String rawCity, String languageCode) {
    final trimmed = rawCity.trim();
    if (trimmed.isEmpty) return '';
    if (languageCode == 'zh' || languageCode == 'zh_hant') return trimmed;
    var stripped = trimmed;
    for (final suffix in const ['特别行政区', '自治区', '市', '区', '县']) {
      if (stripped.endsWith(suffix) && stripped.length > suffix.length + 1) {
        stripped = stripped.substring(0, stripped.length - suffix.length);
        break;
      }
    }
    return _zhCityToRoman[stripped] ?? _zhCityToRoman[trimmed] ?? stripped;
  }

  /// 系统语言变化时清空缓存，确保下一次播报立刻切换为新语言的 TTS 引擎。
  void resetLanguageCache() {
    _initialized = false;
    _activeLanguage = '';
    _activeRemoteFallback = false;
  }

  /// 只有“系统缺少语言包”且用户允许联网兜底时才请求在线合成。
  static bool shouldUseRemoteFallback({
    required bool languageMissing,
    required bool userEnabled,
  }) {
    return languageMissing && userEnabled;
  }

  /// 返回实际播报语言。优先跟随系统语言；系统语言不在内置文案范围时，
  /// TTS 仍尝试使用系统 BCP-47 标签，文案安全回退到英语。
  static ({String textCode, String ttsTag}) resolveLanguage({
    required String appLanguageCode,
    required bool followSystem,
    ui.Locale? systemLocale,
  }) {
    if (!followSystem) {
      final normalized = AppStrings.normalize(appLanguageCode);
      return (textCode: normalized, ttsTag: _ttsTag(normalized));
    }
    final locale = systemLocale ??
        (ui.PlatformDispatcher.instance.locales.isNotEmpty
            ? ui.PlatformDispatcher.instance.locales.first
            : ui.PlatformDispatcher.instance.locale);
    final mapped = AppStrings.fromLocale(locale);
    final language = locale.languageCode.toLowerCase();
    final country = (locale.countryCode ?? '').toUpperCase();
    final tag = country.isEmpty ? language : '$language-$country';
    final supported = const {
      'zh',
      'en',
      'ja',
      'ko',
      'es',
      'fr',
      'de',
    }.contains(language);
    return (
      textCode: supported ? mapped : 'en',
      ttsTag: supported ? _ttsTag(mapped) : tag,
    );
  }

  /// 初始化本地 TTS 并检测目标语言包是否真实安装；
  /// 返回 `true` 表示需要走在线语音合成兜底。
  Future<bool> _ensureInit(String languageCode, {String? explicitTag}) async {
    final tag = explicitTag ?? _ttsTag(languageCode);
    if (_initialized && _activeLanguage == tag) return _activeRemoteFallback;

    var needsRemote = false;
    try {
      var targetTag = tag;
      try {
        final avail = await _tts.isLanguageAvailable(tag);
        final ok = avail == true || avail == 1;
        if (!ok && tag.contains('-')) {
          final shortTag = tag.split('-').first;
          final shortAvail = await _tts.isLanguageAvailable(shortTag);
          if (shortAvail == true || shortAvail == 1) {
            targetTag = shortTag;
          } else {
            needsRemote = true;
          }
        } else if (!ok) {
          needsRemote = true;
        }
      } catch (e) {
        // 部分平台不支持 isLanguageAvailable，尝试匹配 getVoices 或直接 setLanguage。
        AppLog.instance.warn('voice', '语言可用性检查失败，按系统语音尝试', e);
      }

      if (!needsRemote) {
        final setRes = await _tts.setLanguage(targetTag);
        // flutter_tts 在 Android 上返回 0 / -1 / -2 表示语言包缺失或不支持。
        if (setRes is int && setRes <= 0) {
          needsRemote = true;
        }
      }

      var hasFemaleVoice = false;
      if (!needsRemote) {
        await _tts.awaitSpeakCompletion(true);
        await _tts.setSpeechRate(0.40);
        await _tts.setVolume(1.0);
        hasFemaleVoice = await _applyFemaleVoice(targetTag);
        // 系统没有明确的女声时轻微提高音调；若已选到女声则保持自然音高。
        await _tts.setPitch(hasFemaleVoice ? 1.0 : 1.08);
      }

      _activeLanguage = tag;
      _activeRemoteFallback = needsRemote;
      _initialized = true;
    } catch (e) {
      // 初始化失败会让整段播报静音，必须留痕。
      AppLog.instance.warn('voice', '语音引擎初始化失败，改用在线合成', e);
      _initialized = false;
      needsRemote = true;
    }
    return needsRemote;
  }

  /// 常见系统女声名称片段。不同 ROM/引擎命名不统一，因此同时依赖 iOS 的
  /// `gender=female` 字段和这些名称关键词做尽力匹配。
  static const List<String> _femaleVoiceNameHints = <String>[
    'female',
    'woman',
    'girl',
    'samantha',
    'victoria',
    'karen',
    'moira',
    'tessa',
    'fiona',
    'serena',
    'allison',
    'susan',
    'zira',
    'jenny',
    'aria',
    'natasha',
    'olivia',
    'emma',
    'xiaoxiao',
    'xiaoyi',
    'xiaomeng',
    'xiaohan',
    'xiaoxuan',
    'xiaoyan',
    'xiaorui',
    'tingting',
    'meijia',
    'sinji',
    'kyoko',
    'haruka',
    'nanami',
    'aoi',
    'yui',
    'mizuki',
    'sayaka',
    'erika',
    'ayumi',
    'sunhi',
    'narae',
    'yuna',
    'minji',
    'seoyeon',
    'monica',
    'paulina',
    'lucia',
    'elena',
    'laura',
    'maria',
    'camila',
    'valeria',
    'ximena',
    'amelie',
    'audrey',
    'marie',
    'claire',
    'julie',
    'celeste',
    'denise',
    'anna',
    'petra',
    'julia',
    'lena',
    'marlene',
    'eva',
    'katja',
  ];

  static Map<String, String> _toStringVoiceMap(dynamic raw) {
    if (raw is Map) {
      return raw.map(
        (key, value) => MapEntry(key.toString(), value?.toString() ?? ''),
      );
    }
    return <String, String>{};
  }

  static int? _localeMatchScore(String voiceLocale, String targetTag) {
    final voice = voiceLocale.replaceAll('_', '-').toLowerCase();
    final target = targetTag.replaceAll('_', '-').toLowerCase();
    final voiceParts = voice.split('-');
    final targetParts = target.split('-');
    if (voiceParts.isEmpty || voiceParts.first != targetParts.first) {
      return null;
    }

    final voiceCountry = voiceParts.length > 1 ? voiceParts[1] : '';
    final targetCountry = targetParts.length > 1 ? targetParts[1] : '';
    if (voice == target) return 100;
    if (targetCountry.isNotEmpty && voiceCountry == targetCountry) return 92;
    if (target.startsWith('zh-') && targetCountry == 'tw') {
      if (const {'tw', 'hk', 'mo'}.contains(voiceCountry) ||
          voice.contains('hant')) {
        return 88;
      }
    }
    return 70;
  }

  static int _femaleVoiceScore(Map<String, String> voice) {
    final gender = (voice['gender'] ?? '').toLowerCase();
    if (gender.contains('female')) return 1000;
    if (gender == 'male' ||
        (gender.contains('male') && !gender.contains('female'))) {
      return -1000;
    }

    final name = (voice['name'] ?? '').toLowerCase();
    for (final hint in _femaleVoiceNameHints) {
      if (name.contains(hint)) return 120;
    }
    return 0;
  }

  /// 从系统 TTS 声音列表中选择目标语言女声；找不到可信女声时返回 null。
  static Map<String, String>? chooseFemaleVoice(
    dynamic voices,
    String targetTag,
  ) {
    if (voices is! List) return null;

    Map<String, String>? best;
    var bestScore = 0;
    for (final raw in voices) {
      final voice = _toStringVoiceMap(raw);
      final locale = voice['locale'] ?? '';
      final localeScore = _localeMatchScore(locale, targetTag);
      if (localeScore == null) continue;

      final femaleScore = _femaleVoiceScore(voice);
      if (femaleScore <= 0) continue;

      final score = localeScore + femaleScore;
      if (score > bestScore) {
        bestScore = score;
        best = voice;
      }
    }
    return best == null ? null : Map<String, String>.from(best);
  }

  Future<bool> _applyFemaleVoice(String targetTag) async {
    try {
      final voices = await _tts.getVoices;
      final voice = chooseFemaleVoice(voices, targetTag);
      if (voice == null) return false;
      final result = await _tts.setVoice(voice);
      return result is int && result > 0;
    } catch (e) {
      AppLog.instance.warn('voice', '设置女声失败，退回默认音色', e);
      return false;
    }
  }

  /// 长句按标点和长度切分，避免免费合成接口 URL 过长或被截断。
  static List<String> splitSpeechChunks(String text, {int maxRunes = 120}) {
    final normalized = text.trim();
    if (normalized.isEmpty) return const [];

    final runes = normalized.runes.toList(growable: false);
    if (runes.length <= maxRunes) return [normalized];

    const breakRunes = <int>{
      0x3002, // 。
      0xFF01, // ！
      0xFF1F, // ？
      0xFF1B, // ；
      0xFF0C, // ，
      0x3001, // 、
      0x002E, // .
      0x0021, // !
      0x003F, // ?
      0x003B, // ;
      0x002C, // ,
    };

    final chunks = <String>[];
    var start = 0;
    while (start < runes.length) {
      var end = start + maxRunes;
      if (end >= runes.length) {
        end = runes.length;
      } else {
        final minimumBreak = start + (maxRunes * 0.45).floor();
        var breakAt = -1;
        for (var i = end - 1; i >= minimumBreak; i--) {
          if (breakRunes.contains(runes[i])) {
            breakAt = i + 1;
            break;
          }
        }
        if (breakAt > start) end = breakAt;
      }

      final piece = String.fromCharCodes(runes.sublist(start, end)).trim();
      if (piece.isNotEmpty) chunks.add(piece);
      start = end;
    }
    return chunks;
  }

  Future<Directory?> _synthCacheDirectory() async {
    final cached = _synthCacheDir;
    if (cached != null) return cached;
    try {
      final base = await getTemporaryDirectory();
      final dir = Directory('${base.path}/voice_synth_cache');
      if (!await dir.exists()) await dir.create(recursive: true);
      _synthCacheDir = dir;
      return dir;
    } catch (_) {
      return null;
    }
  }

  static bool _looksLikeMp3(Uint8List bytes) {
    if (bytes.length < 3) return false;
    final hasId3 = bytes[0] == 0x49 && bytes[1] == 0x44 && bytes[2] == 0x33;
    final hasFrameSync = bytes[0] == 0xFF && (bytes[1] & 0xE0) == 0xE0;
    return hasId3 || hasFrameSync;
  }

  /// 合成缓存最长保留时间：超过 30 天的音频即使数量没到上限也清掉。
  ///
  /// 播报文本可能随版本/措辞变化，老缓存大概率再也不会命中，只靠“最多 160 个”
  /// 的数量上限会让长期使用的设备一直留着一批远古文件。
  static const Duration cacheMaxAge = Duration(days: 30);

  /// 删除目录里超过 [cacheMaxAge] 的 .mp3，返回删除数量。
  /// [now] 仅用于测试注入时间。
  @visibleForTesting
  static Future<int> purgeExpiredCacheFiles(Directory dir, {DateTime? now}) async {
    var removed = 0;
    try {
      final cutoff = (now ?? DateTime.now()).subtract(cacheMaxAge);
      await for (final entity in dir.list()) {
        if (entity is! File || !entity.path.endsWith('.mp3')) continue;
        try {
          if (entity.lastModifiedSync().isBefore(cutoff)) {
            await entity.delete();
            removed++;
          }
        } catch (_) {
          // 单个文件删失败不影响其余清理。
        }
      }
    } catch (e) {
      AppLog.instance.warn('voice', '过期语音缓存清理失败', e);
    }
    return removed;
  }

  /// 限制合成缓存：先按时间清过期文件，再按数量 LRU 收敛。
  Future<void> _trimCacheIfNeeded(Directory dir) async {
    try {
      await purgeExpiredCacheFiles(dir);

      final files = <File>[];
      await for (final entity in dir.list()) {
        if (entity is File && entity.path.endsWith('.mp3')) files.add(entity);
      }
      if (files.length <= 160) return;

      files.sort(
        (a, b) => a.lastModifiedSync().compareTo(b.lastModifiedSync()),
      );
      final removeCount = files.length - 120;
      for (var i = 0; i < removeCount; i++) {
        await files[i].delete();
      }
    } catch (_) {
      // 缓存清理失败不影响播报。
    }
  }

  /// 清除在线合成产生的临时 MP3，返回删除文件数。
  Future<int> clearSynthesisCache() async {
    final dir = await _synthCacheDirectory();
    if (dir == null || !await dir.exists()) return 0;
    var count = 0;
    try {
      await for (final entity in dir.list()) {
        if (entity is File && entity.path.endsWith('.mp3')) {
          await entity.delete();
          count++;
        }
      }
    } catch (_) {
      // 缓存清理失败不影响播报。
    }
    return count;
  }

  /// 在线合成源与每源超时（秒）。两家都在国内、都免密钥。
  static const String _baiduHost = 'fanyi.baidu.com';
  static const String _youdaoHost = 'dict.youdao.com';
  static const String _googleHost = 'translate.googleapis.com';
  static const int _perSourceTimeoutSec = 6;

  /// 谷歌的连通性探测只做一次、只花 2.5 秒：判错也不至于每次都干等。
  static const int _probeTimeoutMs = 2500;

  /// 中国大区矩形（含海南，留了点余量）。坐标落在外面的按境外处理。
  static const double _cnMinLat = 18.1;
  static const double _cnMaxLat = 53.6;
  static const double _cnMinLon = 73.5;
  static const double _cnMaxLon = 135.1;

  /// 坐标是否落在中国大区矩形内；纯函数，方便测试。
  static bool isInChinaBox(double lat, double lon) =>
      lat >= _cnMinLat &&
      lat <= _cnMaxLat &&
      lon >= _cnMinLon &&
      lon <= _cnMaxLon;

  /// 手机时区是不是明显不在中国（东八区）。
  ///
  /// 只把"不是 +8"当境外证据：+8 的地区很多，不能反推一定在国内。
  static bool timezoneLooksOverseas(Duration offset) =>
      offset != const Duration(hours: 8);

  /// 语言标签 → 谷歌朗读参数（谷歌要完整的 BCP-47 标签）。
  static String? googleLang(String tag) {
    final String c = tag.toLowerCase().replaceAll('_', '-');
    if (c.startsWith('zh-hant') ||
        c.startsWith('zh-tw') ||
        c.startsWith('zh-hk')) {
      return 'zh-TW';
    }
    switch (_primaryLang(c)) {
      case 'zh':
        return 'zh-CN';
      case 'en':
        return 'en';
      case 'ja':
        return 'ja';
      case 'ko':
        return 'ko';
      case 'es':
        return 'es';
      case 'fr':
        return 'fr';
      case 'de':
        return 'de';
      default:
        return null;
    }
  }

  /// 同一个源"本次运行"连续失败几次就不再找它，免得每次白白等超时。
  static const int _maxConsecutiveFailures = 3;
  final Map<String, int> _sourceFailures = <String, int>{};
  Future<List<String>>? _sourceOrderFuture;

  static const String _remoteUserAgent =
      'Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/120.0 Mobile Safari/537.36';

  /// 把 BCP-47 标签（en-US / zh-TW / ja-JP…）压成主语言代号。
  ///
  /// 注意不能用 AppStrings.normalize：它会把"不认识"的值回退成 zh，
  /// 那样 en-US 会被当成中文，拿中文朗读去念英文。
  static String _primaryLang(String code) {
    final String c = code.toLowerCase().replaceAll('_', '-');
    if (c.startsWith('zh-hant') ||
        c.startsWith('zh-tw') ||
        c.startsWith('zh-hk')) {
      return 'zh_hant';
    }
    return c.split('-').first;
  }

  /// 语言标签 → 百度朗读参数；百度只支持中/英/日/韩，其它返回 null。
  static String? baiduLang(String code) {
    switch (_primaryLang(code)) {
      case 'zh':
      case 'zh_hant':
        return 'zh';
      case 'en':
        return 'en';
      case 'ja':
        return 'jp';
      case 'ko':
        return 'kor';
      default:
        return null;
    }
  }

  /// 语言标签 → 有道发音参数；有道支持中/英/日/韩/西/法/德。
  static String? youdaoLang(String code) {
    switch (_primaryLang(code)) {
      case 'zh':
      case 'zh_hant':
        return 'zh';
      case 'en':
        return 'en';
      case 'ja':
        return 'ja';
      case 'ko':
        return 'ko';
      case 'es':
        return 'es';
      case 'fr':
        return 'fr';
      case 'de':
        return 'de';
      default:
        return null;
    }
  }

  /// 有道是"词典发音"接口：只认它词库里的词条，整句基本必失败。
  /// 因此只在短句（≤24 字）时拿它兜底，省一次白等。
  static bool shouldTryYoudao(String text) =>
      text.trim().runes.length <= 24;

  /// 缓存键带"源 + 语言 + 文本"：换源后不会把上一家的音频当成本家的。
  static String remoteCacheKey(String source, String tag, String text) =>
      sha256.convert(utf8.encode('voice-cache-v2|$source|$tag|$text')).toString();

  /// 三条依据任一成立即视为境外：定位坐标出了中国大区、时区不是东八区、
  /// 天气城市不在内置中国城市表里。都不成立按境内处理（宁可漏判成境内）。
  ///
  /// 结果每次运行只算一次；判为境外时再探一次谷歌能不能连（2.5 秒上限）。
  Future<List<String>> _sourceOrder() =>
      _sourceOrderFuture ??= _resolveSourceOrder();

  Future<List<String>> _resolveSourceOrder() async {
    // 测试环境不联网、也不做判定，固定走国内两家。
    if (Platform.environment.containsKey('FLUTTER_TEST')) {
      return const <String>['baidu', 'youdao'];
    }

    final List<String> reasons = <String>[];
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();

      // 依据一：缓存的定位坐标。
      // 键名与 LocationService._kFixJson 必须一致（那边是私有的，只能写字面量）。
      try {
        final Object? decoded = jsonDecode(
          prefs.getString('clock_location_fix_json') ?? '',
        );
        if (decoded is Map) {
          final double? lat = (decoded['lat'] as num?)?.toDouble();
          final double? lon = (decoded['lon'] as num?)?.toDouble();
          if (lat != null && lon != null && !isInChinaBox(lat, lon)) {
            reasons.add(
              '定位在境外(${lat.toStringAsFixed(1)},${lon.toStringAsFixed(1)})',
            );
          }
        }
      } catch (e) {
        AppLog.instance.warn('voice', '境外判定：定位缓存解析失败', e);
      }

      // 依据二：时区。
      final Duration offset = DateTime.now().timeZoneOffset;
      if (timezoneLooksOverseas(offset)) {
        final int hours = offset.inMinutes ~/ 60;
        reasons.add('时区${hours >= 0 ? '+' : ''}$hours');
      }

      // 依据三：天气城市不在中国城市表里。
      // 键名与 SettingsService._kWeatherCity 等价的 'clock_weather_city' 必须一致。
      final String city = (prefs.getString('clock_weather_city') ?? '').trim();
      if (city.isNotEmpty && ChinaCityResolver.byName(city) == null) {
        reasons.add('天气城市「$city」不在中国城市表');
      }
    } catch (e) {
      AppLog.instance.warn('voice', '境外判定失败，按境内处理', e);
    }

    if (reasons.isEmpty) {
      AppLog.instance.info('voice', '境外判定：境内，在线语音走百度→有道');
      return const <String>['baidu', 'youdao'];
    }

    final bool googleOk = await _probeGoogle();
    if (!googleOk) {
      AppLog.instance.info(
        'voice',
        '境外判定：${reasons.join('、')}，但谷歌连不上，仍走百度→有道',
      );
      return const <String>['baidu', 'youdao'];
    }
    AppLog.instance.info(
      'voice',
      '境外判定：${reasons.join('、')}，谷歌可用，优先谷歌',
    );
    return const <String>['google', 'baidu', 'youdao'];
  }

  /// 谷歌能不能连：一次 GET，2.5 秒内没结果就当连不上。
  Future<bool> _probeGoogle() async {
    final HttpClient client = HttpClient()
      ..connectionTimeout = const Duration(milliseconds: _probeTimeoutMs);
    try {
      final HttpClientRequest req = await client
          .getUrl(
            Uri.https(_googleHost, '/translate_tts', <String, String>{
              'ie': 'UTF-8',
              'client': 'tw-ob',
              'tl': 'en',
              'q': 'ok',
            }),
          )
          .timeout(const Duration(milliseconds: _probeTimeoutMs));
      req.headers.set(HttpHeaders.userAgentHeader, _remoteUserAgent);
      final HttpClientResponse resp = await req
          .close()
          .timeout(const Duration(milliseconds: _probeTimeoutMs));
      await resp.drain<void>();
      final bool ok = resp.statusCode == HttpStatus.ok;
      AppLog.instance.info('voice', '谷歌探测：HTTP ${resp.statusCode}');
      return ok;
    } catch (e) {
      AppLog.instance.warn('voice', '谷歌探测失败，本次运行不试谷歌', e);
      return false;
    } finally {
      client.close(force: true);
    }
  }

  /// 合成单个语音片段并写入缓存；失败时返回 null，由上层回退系统 TTS。
  ///
  /// 顺序：境内 百度 → 有道；境外且谷歌可用时 谷歌 → 百度 → 有道。
  /// 全部失败才放弃（上层会用系统语音兜底）。
  Future<File?> _synthesizeChunk(String text, String tag) async {
    final dir = await _synthCacheDirectory();
    if (dir == null) return null;

    final List<String> order = await _sourceOrder();
    for (final String source in order) {
      if (source == 'youdao' && !shouldTryYoudao(text)) continue;
      if ((_sourceFailures[source] ?? 0) >= _maxConsecutiveFailures) continue;
      final File? file = await _fetchFromSource(source, text, tag, dir);
      if (file != null) {
        _sourceFailures[source] = 0;
        return file;
      }
      _sourceFailures[source] = (_sourceFailures[source] ?? 0) + 1;
    }
    return null;
  }

  /// 从指定源取一段语音，成功落盘返回文件，失败返回 null（不抛）。
  Future<File?> _fetchFromSource(
    String source,
    String text,
    String tag,
    Directory dir,
  ) async {
    final String? lang = switch (source) {
      'baidu' => baiduLang(tag),
      'youdao' => youdaoLang(tag),
      _ => googleLang(tag),
    };
    if (lang == null) return null;

    final String key = remoteCacheKey(source, tag, text);
    final File file = File('${dir.path}/$key.mp3');
    if (await file.exists()) {
      if (await file.length() > 1000) return file;
      await file.delete();
    }

    final Uri uri = switch (source) {
      'baidu' => Uri.https(_baiduHost, '/gettts', <String, String>{
          'lan': lang,
          'text': text,
          'spd': '3',
          'source': 'web',
        }),
      'youdao' => Uri.https(_youdaoHost, '/dictvoice', <String, String>{
          'audio': text,
          'le': lang,
          'type': '2',
        }),
      _ => Uri.https(_googleHost, '/translate_tts', <String, String>{
          'ie': 'UTF-8',
          'client': 'tw-ob',
          'tl': lang,
          'q': text,
        }),
    };

    final HttpClient client = HttpClient()
      ..connectionTimeout = const Duration(seconds: _perSourceTimeoutSec);
    try {
      final HttpClientRequest req = await client
          .getUrl(uri)
          .timeout(const Duration(seconds: _perSourceTimeoutSec));
      req.headers.set(HttpHeaders.userAgentHeader, _remoteUserAgent);
      final HttpClientResponse resp = await req.close().timeout(
        const Duration(seconds: _perSourceTimeoutSec),
      );
      if (resp.statusCode != HttpStatus.ok) {
        AppLog.instance.warn('voice', '$source 返回 HTTP ${resp.statusCode}');
        await resp.drain<void>();
        return null;
      }

      // 整段读取也要有时间上限：对方只发一半就卡住时不能一直等。
      final Uint8List bytes = await (() async {
        final BytesBuilder builder = BytesBuilder();
        await for (final List<int> chunk in resp) {
          builder.add(chunk);
        }
        return builder.takeBytes();
      })()
          .timeout(const Duration(seconds: _perSourceTimeoutSec * 2));

      if (bytes.length < 1000 || !_looksLikeMp3(bytes)) {
        AppLog.instance.warn('voice', '$source 返回内容不像音频，丢弃');
        return null;
      }

      await file.writeAsBytes(bytes, flush: true);
      await _trimCacheIfNeeded(dir);
      return file;
    } catch (e) {
      AppLog.instance.warn('voice', '$source 语音请求失败', e);
      if (await file.exists()) {
        await file.delete().catchError((_) => file);
      }
      return null;
    } finally {
      client.close(force: true);
    }
  }

  Future<bool> _playCachedFile(File file, int runeCount) async {
    final player = _audioPlayer ??= AudioPlayer();
    await player.stop();

    final done = Completer<void>();
    final StreamSubscription<void> completeSub =
        player.onPlayerComplete.listen((_) {
      if (!done.isCompleted) done.complete();
    });

    // 真实的音频时长：拿到就按它等，拿不到才按字数估算（英语读得慢，宁长勿短）。
    Duration? realDuration;
    final StreamSubscription<Duration> durationSub =
        player.onDurationChanged.listen((Duration d) {
      if (d > Duration.zero) realDuration = d;
    });

    try {
      await player.play(DeviceFileSource(file.path));
      // 最多等 2 秒让播放器报出时长；报不出来就走估算。已播完就不再等，免得句间空档。
      for (int i = 0; i < 20 && realDuration == null && !done.isCompleted; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      final int estimateSec = (8 + runeCount / 4).clamp(10, 40).toInt();
      final Duration limit =
          (realDuration ?? Duration(seconds: estimateSec)) +
          const Duration(seconds: 2);
      await done.future.timeout(
        limit,
        onTimeout: () async {
          if (!done.isCompleted) await player.stop();
        },
      );
      return true;
    } catch (e) {
      AppLog.instance.warn('voice', '合成语音播放失败', e);
      return false;
    } finally {
      await completeSub.cancel();
      await durationSub.cancel();
    }
  }

  /// 系统缺少对应语言语音包时，在线合成、缓存并顺序播放。
  /// 若已有片段成功播放，则不再让系统 TTS 重播整句，避免内容重复。
  Future<bool> _speakViaRemoteSynth(String text, String tag) async {
    if (Platform.environment.containsKey('FLUTTER_TEST')) return false;

    var playedAny = false;
    for (final chunk in splitSpeechChunks(text)) {
      try {
        final file = await _synthesizeChunk(chunk, tag);
        if (file == null) break;
        final ok = await _playCachedFile(file, chunk.runes.length);
        if (!ok) break;
        playedAny = true;
      } catch (e) {
        AppLog.instance.warn('voice', '分段播报中断', e);
        break;
      }
    }
    return playedAny;
  }

  /// 播报前的最后一道清洗。
  static String sanitizeForSpeech(String raw) {
    var text = raw;
    text = text.replaceAll(RegExp(r'\{[^{}]*\}'), '');
    text = text.replaceAll(RegExp(r'[_*#`~|<>\[\]]'), '');
    text = text.replaceAll(RegExp(r'\s{2,}'), ' ');
    text = text.replaceAll(RegExp(r'([。，、；：!?.,;:])\1+'), r'$1');
    text = text.replaceAll(RegExp(r'^[。，、；：!?.,;:\s]+'), '');
    text = text.replaceAll(RegExp(r'\s+([。，、；：!?.,;:])'), r'$1');
    return text.trim();
  }

  Future<bool> speakText(
    String text, {
    String? languageCode,
    String? ttsTag,
    bool allowOnlineFallback = true,
  }) {
    final normalized = sanitizeForSpeech(text);
    if (normalized.isEmpty) return Future<bool>.value(true);
    // 用户未同意隐私政策时，只允许系统本地 TTS，不请求在线语音合成。
    final bool onlineAllowed =
        allowOnlineFallback && PrivacyConsentService.instance.networkAllowed;
    final task = _speechQueue.catchError((_) => false).then((_) async {
      final tag =
          ttsTag ?? (languageCode != null ? _ttsTag(languageCode) : 'zh-CN');
      var needsRemote = false;
      if (languageCode != null) {
        needsRemote = await _ensureInit(languageCode, explicitTag: tag);
      }
      final useRemote = shouldUseRemoteFallback(
        languageMissing: needsRemote,
        userEnabled: onlineAllowed,
      );
      if (useRemote) {
        final remoteOk = await _speakViaRemoteSynth(normalized, tag);
        if (remoteOk) return true;
      }

      try {
        final result = await _tts.speak(normalized);
        final localFailed = result is int && result <= 0;
        if (localFailed) {
          if (onlineAllowed && !useRemote) {
            return await _speakViaRemoteSynth(normalized, tag);
          }
          return false;
        }
        return true;
      } catch (e) {
        // 本地 TTS 调用异常时，再兜底尝试一次在线合成。
        AppLog.instance.warn('voice', '本地语音引擎调用失败', e);
        if (onlineAllowed && !useRemote) {
          return await _speakViaRemoteSynth(normalized, tag);
        }
        return false;
      }
    });
    _speechQueue = task;
    return task;
  }

  Future<bool> speakTime(
    DateTime now, {
    required bool is24Hour,
    String languageCode = 'zh',
    bool followSystemLanguage = true,
    bool allowOnlineFallback = true,
    ui.Locale? systemLocale,
  }) async {
    final resolved = resolveLanguage(
      appLanguageCode: languageCode,
      followSystem: followSystemLanguage,
      systemLocale: systemLocale,
    );
    final code = resolved.textCode;
    final strings = AppStrings(code);
    final spokenTime = _formatSpokenTime(
      now: now,
      code: code,
      strings: strings,
      is24Hour: is24Hour,
    );
    return speakText(
      spokenTime,
      languageCode: code,
      ttsTag: resolved.ttsTag,
      allowOnlineFallback: allowOnlineFallback,
    );
  }

  /// 将小时映射为自然中文时段词（用于整点与组合语音播报开头）。
  static String chineseDayPeriod(int hour) {
    final h = hour % 24;
    if (h == 0 || h == 23) return '半夜';
    if (h >= 1 && h <= 4) return '凌晨';
    if (h >= 5 && h <= 8) return '早上';
    if (h >= 9 && h <= 11) return '上午';
    if (h >= 12 && h <= 13) return '中午';
    if (h >= 14 && h <= 17) return '下午';
    return '晚上';
  }

  /// 整点/当前时间播报前缀（例如「现在是早上」「现在是中午」「现在是半夜」）。
  static String _formatSpokenTime({
    required DateTime now,
    required String code,
    required AppStrings strings,
    required bool is24Hour,
  }) {
    final hour12 = now.hour % 12 == 0 ? 12 : now.hour % 12;
    final displayHour = is24Hour ? now.hour : hour12;
    final minute = now.minute;
    if (code == 'zh' || code == 'zh_hant') {
      final period = chineseDayPeriod(now.hour);
      final h = is24Hour ? now.hour : hour12;
      final tail = minute == 0
          ? (code == 'zh_hant' ? '點整' : '点整')
          : (code == 'zh_hant' ? '點$minute分' : '点$minute分');
      return code == 'zh_hant' ? '現在是$period$h$tail' : '现在是$period$h$tail';
    }
    final timeText = strings.t(
      minute == 0 ? 'announce_time_hour' : 'announce_time',
      <String, String>{'h': '$displayHour', 'm': '$minute'},
    );
    if (is24Hour) return timeText;
    final isAm = now.hour < 12;
    switch (code) {
      case 'ja':
        return '${isAm ? '午前' : '午後'}$timeText';
      case 'ko':
        return '${isAm ? '오전' : '오후'} $timeText';
      case 'en':
        return '$timeText ${isAm ? 'AM' : 'PM'}';
      case 'es':
      case 'fr':
      case 'de':
        return '$timeText ${isAm ? 'a. m.' : 'p. m.'}';
      default:
        return timeText;
    }
  }

  /// 组合播报：天气 + 日期 + 时间（严格按当前系统/应用语言播报）。
  Future<bool> announceNow({
    required DateTime now,
    required String languageCode,
    required bool is24Hour,
    WeatherData? weather,
    bool withWeather = true,
    bool withDate = true,
    bool followSystemLanguage = true,
    bool allowOnlineFallback = true,
    ui.Locale? systemLocale,
  }) async {
    final resolved = resolveLanguage(
      appLanguageCode: languageCode,
      followSystem: followSystemLanguage,
      systemLocale: systemLocale,
    );
    final code = resolved.textCode;
    final speechStrings = AppStrings(code);
    final parts = <String>[];

    if (withWeather) {
      if (weather != null) {
        parts.add(
          speechStrings.t('announce_weather', <String, String>{
            'city': localizeCityForSpeech(weather.city, code),
            'temp': weather.temperatureC.round().toString(),
            'cond': localizedWeatherCondition(
              weather.weatherCode,
              code,
              conditionText: weather.condition,
            ),
          }),
        );
      } else {
        parts.add(speechStrings.t('announce_weather_unavailable'));
      }
    }

    if (withDate) {
      final dateInfo = DateFormatter.buildDateInfo(now, languageCode: code);
      parts.add(
        speechStrings.t('announce_date_full', <String, String>{
          'weekday': dateInfo.weekday,
          'date': dateInfo.gregorianDate,
        }),
      );
      if (dateInfo.lunarDate.trim().isNotEmpty &&
          (code == 'zh' || code == 'zh_hant')) {
        parts.add(dateInfo.lunarDate);
      }
    }

    final spokenTime = _formatSpokenTime(
      now: now,
      code: code,
      strings: speechStrings,
      is24Hour: is24Hour,
    );
    parts.add(spokenTime);

    final separator =
        (code == 'zh' || code == 'zh_hant' || code == 'ja') ? '。' : '. ';
    return speakText(
      parts.join(separator),
      languageCode: code,
      ttsTag: resolved.ttsTag,
      allowOnlineFallback: allowOnlineFallback,
    );
  }

  /// 同时兼容 UAPI (100..999 + 中文状态文本) 与 Open-Meteo WMO (0..99) 的多语言播报映射。
  static String localizedWeatherCondition(
    int code,
    String languageCode, {
    String conditionText = '',
  }) {
    final kind = resolveMicroWeatherKind(
      condition: conditionText,
      weatherCode: code,
    );
    final key = switch (kind) {
      MicroWeatherKind.sunny => 'sunny',
      MicroWeatherKind.clearNight => 'clear_night',
      MicroWeatherKind.partlyCloudy => 'partly',
      MicroWeatherKind.partlyCloudyNight => 'partly_night',
      MicroWeatherKind.overcast => 'overcast',
      MicroWeatherKind.lightRain => 'light_rain',
      MicroWeatherKind.moderateRain => 'moderate_rain',
      MicroWeatherKind.heavyRain => 'heavy_rain',
      MicroWeatherKind.snow => 'snow',
      MicroWeatherKind.fog => 'fog',
      MicroWeatherKind.haze => 'haze',
      MicroWeatherKind.thunderstorm => 'thunder',
      MicroWeatherKind.wind => 'wind',
    };
    return AppStrings(languageCode).condition(key);
  }

  void dispose() {
    _audioPlayer?.dispose();
    _audioPlayer = null;
    _speechQueue = _speechQueue.whenComplete(() async {
      try {
        await _tts.stop();
      } catch (_) {}
    });
  }
}
