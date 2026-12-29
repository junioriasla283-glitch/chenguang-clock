import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// 极轻量本地日志：只记关键节点和失败原因，用来排查“打不开、不更新、播不了”。
///
/// 三条硬约束：
/// 1. 本类只落本地文件，自己不联网；上传只在用户点“一键上传日志”时
///    由 LogUploadService 读取诊断文本后单独执行；
/// 2. 单文件 256KB 滚动，最多留两个文件，长期使用也不会撑大存储；
/// 3. 写失败一律静默吞掉，日志本身绝不能影响时钟正常走。
class AppLog {
  AppLog._();

  static final AppLog instance = AppLog._();

  /// 诊断信息头部显示的版本，升级版本时同步改这一行。
  static const String appVersion = '2.16.8+181';

  static const int _maxBytes = 256 * 1024;
  static const int _keepFiles = 2;

  File? _file;
  bool _ready = false;
  bool _disabled = false;

  /// 首行记录启动时刻，方便对上“是哪一次运行”。
  Future<void> init() async {
    if (_ready || _disabled) return;
    try {
      final Directory base = await getApplicationSupportDirectory();
      final Directory dir = Directory('${base.path}/logs');
      if (!dir.existsSync()) dir.createSync(recursive: true);
      _file = File('${dir.path}/app.log');
      _ready = true;
      info('lifecycle', '应用启动');
    } catch (_) {
      _disabled = true; // 拿不到目录就当日志不可用，不影响功能。
    }
  }

  void info(String tag, String message) => _write('I', tag, message);

  void warn(String tag, String message, [Object? cause]) {
    final String detail = cause == null ? '' : ' | $cause';
    _write('W', tag, '$message$detail');
  }

  void error(String tag, String message, [Object? cause]) {
    final String detail = cause == null ? '' : ' | $cause';
    _write('E', tag, '$message$detail');
  }

  /// 记录异常与调用栈：栈压成单行、最多 8 帧，保证"一条日志一行"。
  void errorWithStack(
    String tag,
    String message,
    Object? cause,
    StackTrace? stack,
  ) {
    final String frames = stack == null
        ? ''
        : stack
              .toString()
              .split('\n')
              .take(8)
              .map((String l) => l.trim())
              .join(' <- ');
    final String detail = <String>[
      if (cause != null) '$cause',
      if (frames.isNotEmpty) frames,
    ].join(' | ');
    error(tag, message, detail.isEmpty ? null : detail);
  }

  void _write(String level, String tag, String message) {
    final File? f = _file;
    if (f == null || _disabled) return;
    try {
      // 同步追加、单行一次写，崩溃前已经发生的记录不会丢。
      f.writeAsStringSync(
        '${_stamp()} $level [$tag] $message\n',
        mode: FileMode.append,
        flush: true,
      );
      _rotateIfNeeded(f);
    } catch (_) {
      // 写日志失败不能让业务跟着失败。
    }
  }

  static String _stamp() {
    final DateTime n = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${n.year}-${two(n.month)}-${two(n.day)} '
        '${two(n.hour)}:${two(n.minute)}:${two(n.second)}';
  }

  void _rotateIfNeeded(File f) {
    try {
      if (f.lengthSync() <= _maxBytes) return;
      if (_keepFiles >= 2) {
        final File old = File('${f.path}.1');
        if (old.existsSync()) old.deleteSync();
        f.renameSync(old.path);
      } else {
        f.deleteSync();
      }
      _file = File(f.path);
    } catch (_) {
      // 滚动失败就继续写原文件，顶多体积大一点。
    }
  }

  /// 读回日志正文（给“导出诊断信息”用）。
  Future<String> readAll() async {
    final File? f = _file;
    if (f == null) return '';
    try {
      final String current = f.existsSync() ? f.readAsStringSync() : '';
      final File old = File('${f.path}.1');
      final String previous = old.existsSync() ? old.readAsStringSync() : '';
      return '$previous$current';
    } catch (_) {
      return '';
    }
  }

  /// 把“设备信息 + 完整日志”写成一个 txt，返回文件路径。
  ///
  /// 优先落到应用外部目录（文件管理器 / 连电脑能看到），拿不到时退回缓存目录。
  Future<({File? file, String body})> exportDiagnostics() async {
    final String body = await buildBody();
    File? out;
    try {
      Directory? dir = await getExternalStorageDirectory();
      dir ??= await getTemporaryDirectory();
      final String stamp = _stamp().replaceAll(RegExp(r'[: ]'), '-');
      out = File('${dir.path}/oled_clock_diagnostics_$stamp.txt');
      out.writeAsStringSync(body, flush: true);
    } catch (_) {
      out = null;
    }
    return (file: out, body: body);
  }

  Future<String> buildBody() async {
    final StringBuffer sb = StringBuffer();
    sb.writeln('辰光时钟 诊断信息');
    sb.writeln('版本：$appVersion');
    sb.writeln('生成时间：${_stamp()}');
    sb.writeln('系统：${Platform.operatingSystem} ${Platform.operatingSystemVersion}');
    sb.writeln('--- 日志开始 ---');
    final String content = await readAll();
    sb.write(content.isEmpty ? '（暂无日志）\n' : content);
    sb.writeln('--- 日志结束 ---');
    return sb.toString();
  }
}
