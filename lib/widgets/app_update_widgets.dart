import 'dart:async';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/app_strings.dart';
import '../services/app_log.dart';
import '../services/log_upload_service.dart';
import '../services/privacy_consent_service.dart';
import '../services/app_update_service.dart';

/// 强调色：与设置页选中态一致的青绿。
const Color _kAccent = Color(0xFF2DD4BF);

String _formatBytes(int bytes) {
  if (bytes <= 0) return '';
  if (bytes >= 1048576) {
    return '${(bytes / 1048576).toStringAsFixed(1)} MB';
  }
  return '${(bytes / 1024).toStringAsFixed(0)} KB';
}

/// 「检查更新」卡片：手动检查入口 + 启动自动检查开关，两者合并在同一张卡里。
///
/// 尺寸与设置页其它卡片保持一致（同样的内边距、图标尺寸、行高），
/// 只靠强调色区分主次，不靠把某一块做得更大更粗。
/// 商店渠道（[UpdateChannel.isStore]）下父级直接不插入本组件。
class AppUpdateSection extends StatefulWidget {
  final Color cardBg;
  final Color fgColor;
  final Color subFgColor;
  final Color dividerColor;

  const AppUpdateSection({
    super.key,
    required this.cardBg,
    required this.fgColor,
    required this.subFgColor,
    required this.dividerColor,
  });

  @override
  State<AppUpdateSection> createState() => _AppUpdateSectionState();
}

class _AppUpdateSectionState extends State<AppUpdateSection> {
  final AppUpdateService _service = AppUpdateService.instance;

  bool _autoCheck = true;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    final value = await AppUpdateService.prefs.autoCheckEnabled();
    if (mounted) setState(() => _autoCheck = value);
  }

  Future<void> _onCheckPressed() async {
    if (_checking) return;
    final strings = AppStrings.of(context);
    setState(() => _checking = true);
    final result = await _service.check();
    if (!mounted) return;
    setState(() => _checking = false);

    switch (result.status) {
      case UpdateStatus.available:
        final info = result.info;
        if (info != null) {
          await showUpdateDialog(context, info: info);
        }
        break;
      case UpdateStatus.upToDate:
        _showSnack(strings.t('upd_latest'));
        break;
      case UpdateStatus.unavailable:
        _showSnack(strings.t('upd_unavailable'));
        break;
      case UpdateStatus.failure:
        _showSnack(strings.t('upd_failed'));
        break;
    }
  }

  void _showSnack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text), duration: const Duration(seconds: 2)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return Container(
      decoration: BoxDecoration(
        color: widget.cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: _kAccent.withValues(alpha: 0.45),
          width: 1.2,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
            onTap: _checking ? null : _onCheckPressed,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 11, 12, 11),
              child: Row(
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: _kAccent.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: const Icon(
                      Icons.system_update_rounded,
                      size: 17,
                      color: _kAccent,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          strings.t('upd_section_title'),
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: widget.fgColor,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _checking
                              ? strings.t('upd_checking')
                              : strings.t('upd_check_sub', <String, String>{
                                  'ver': AppUpdateService.instance.currentName,
                                }),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            height: 1.3,
                            color: widget.subFgColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    height: 32,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: _kAccent,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: _checking
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Color(0xFF06281F),
                            ),
                          )
                        : Text(
                            strings.t('upd_check_now'),
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF06281F),
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ),
          Divider(height: 1, thickness: 1, color: widget.dividerColor),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 2, 8, 2),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        strings.t('upd_auto_title'),
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: widget.fgColor,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        strings.t('upd_auto_sub'),
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.3,
                          color: widget.subFgColor,
                        ),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: _autoCheck,
                  onChanged: (v) async {
                    setState(() => _autoCheck = v);
                    await AppUpdateService.prefs.setAutoCheck(v);
                  },
                  activeThumbColor: _kAccent,
                  activeTrackColor: _kAccent.withValues(alpha: 0.35),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 弹出更新对话框。返回 true 表示用户选择“以后再说”，静默场景据此跳过该版本。
Future<bool?> showUpdateDialog(
  BuildContext context, {
  required UpdateInfo info,
}) {
  return showDialog<bool>(
    context: context,
    barrierDismissible: !info.forceUpdate,
    builder: (_) => _UpdateDialog(info: info),
  );
}

enum _DownloadPhase { idle, downloading, ready, error }

class _UpdateDialog extends StatefulWidget {
  final UpdateInfo info;

  const _UpdateDialog({required this.info});

  @override
  State<_UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<_UpdateDialog> {
  final ApkInstaller _installer = const ApkInstaller();

  _DownloadPhase _phase = _DownloadPhase.idle;
  double _progress = 0;
  int _received = 0;
  int _total = 0;
  String? _errorKey;
  String? _apkPath;
  bool _needPermission = false;
  bool _cancelRequested = false;
  bool _busy = false;

  /// 每次点下载/点取消都自增。旧的一轮下载收尾时代号对不上，
  /// 就不许再改界面状态，免得把新一轮的进度盖回“待下载”。
  int _runId = 0;

  /// 当前进行到哪一步：probe（选线路）/ download（下载）/ verify（校验）/
  /// install（准备安装）。每个阶段都在界面上直说，别让用户干等。
  String _stage = 'probe';

  @override
  void initState() {
    super.initState();
    _total = widget.info.fileSize;
  }

  Future<void> _startDownload() async {
    final int run = ++_runId;
    setState(() {
      _phase = _DownloadPhase.downloading;
      _progress = 0;
      _received = 0;
      _errorKey = null;
      _cancelRequested = false;
      _stage = 'probe';
      _busy = false;
    });

    try {
      final file = await AppUpdateService.instance.downloadApk(
        widget.info,
        onProgress: (received, total) {
          if (!mounted || run != _runId) return;
          setState(() {
            _received = received;
            if (total > 0) {
              _total = total;
              _progress = (received / total).clamp(0.0, 1.0);
            }
          });
        },
        onPhase: (phase) {
          if (!mounted || run != _runId) return;
          if (phase != _stage) setState(() => _stage = phase);
        },
        isCancelled: () => _cancelRequested || run != _runId,
      );
      if (!mounted || run != _runId) return;
      setState(() {
        _phase = _DownloadPhase.ready;
        _apkPath = file.path;
        _progress = 1;
        _stage = 'download';
      });
      // 匿名计数：只报“某个版本被下载并校验通过”，不含设备号/机型/账号。
      // 未同意隐私政策或未配置上传通道时，本方法内部直接跳过。
      if (PrivacyConsentService.instance.accepted) {
        unawaited(
          LogUploadService.reportUpdateDownloaded(
            versionCode: widget.info.versionCode,
            versionName: widget.info.versionName,
          ),
        );
      }
    } on UpdateCancelledException {
      if (!mounted || run != _runId) return;
      setState(() {
        _phase = _DownloadPhase.idle;
      });
    } on UpdateChecksumException {
      if (!mounted || run != _runId) return;
      setState(() {
        _phase = _DownloadPhase.error;
        _errorKey = 'upd_checksum_error';
      });
    } catch (e) {
      AppLog.instance.warn('update', '下载更新包失败', e);
      if (!mounted || run != _runId) return;
      setState(() {
        _phase = _DownloadPhase.error;
        _errorKey = 'upd_download_error';
      });
    }
  }

  /// 取消：界面立刻回到“待下载”，后台那一轮由代号作废 + 取消标记收尾。
  /// 以前只设了个标记，卡在测速阶段时没人看它，用户就以为取消键坏了。
  void _cancelDownload() {
    _runId++;
    _cancelRequested = true;
    setState(() {
      _phase = _DownloadPhase.idle;
      _progress = 0;
      _received = 0;
    });
  }

  Future<void> _install() async {
    final path = _apkPath;
    if (path == null || _busy) return;
    setState(() {
      _busy = true;
      _stage = 'install';
    });
    final ok = await _installer.install(path);
    if (!mounted) return;
    setState(() {
      _busy = false;
      // false 时原生已跳“未知来源”授权页；展示引导文案，用户返回后会自动续装。
      _needPermission = !ok;
    });
    if (!ok) {
      // 再确保一次设置页被拉起（个别机型 onResume 自动续装不生效时，
      // 用户可点弹窗里的按钮手动前往）。
      await _installer.openUnknownSourcesSettings();
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final notes = widget.info.notesFor(strings.code);
    final sizeText = _formatBytes(widget.info.fileSize);
    final percent = (_progress * 100).clamp(0, 100).toStringAsFixed(0);

    return PopScope(
      canPop: _phase != _DownloadPhase.downloading && !widget.info.forceUpdate,
      child: Dialog(
        backgroundColor: cs.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: ConstrainedBox(
          // 说明一长就容易把按钮顶出屏幕：给弹窗封顶，内容在中间区域滚动。
          constraints: BoxConstraints(
            maxWidth: 420,
            maxHeight: MediaQuery.of(context).size.height * 0.82,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: _kAccent.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.system_update_rounded,
                        size: 19,
                        color: _kAccent,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            strings.t(
                              widget.info.important
                                  ? 'upd_important_title'
                                  : 'upd_found_title',
                            ),
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: cs.onSurface,
                            ),
                          ),
                          Text(
                            'v${widget.info.versionName}'
                            '${sizeText.isNotEmpty ? '  ·  $sizeText' : ''}',
                            style: TextStyle(
                              fontSize: 12,
                              color: cs.onSurface.withValues(alpha: 0.6),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (widget.info.important) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.fromLTRB(10, 9, 10, 9),
                            decoration: BoxDecoration(
                              color: _kAccent.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: _kAccent.withValues(alpha: 0.45),
                              ),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(
                                  Icons.priority_high_rounded,
                                  size: 16,
                                  color: _kAccent,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    strings.t('upd_important_hint'),
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      height: 1.45,
                                      color:
                                          cs.onSurface.withValues(alpha: 0.85),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        if (notes.isNotEmpty) ...[
                          const SizedBox(height: 14),
                          Text(
                            strings.t('upd_notes_title'),
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: cs.onSurface,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            notes,
                            style: TextStyle(
                              fontSize: 12.5,
                              height: 1.55,
                              color: cs.onSurface.withValues(alpha: 0.78),
                            ),
                          ),
                          // 说明已经在 App 内完整显示，正常情况不引导用户跳网页；
                          // 只有清单里确实没给完整说明时，才给一个归档入口兜底。
                          if (widget.info.notesUrl.isNotEmpty &&
                              widget.info.releaseNotesFull == null) ...[
                            const SizedBox(height: 6),
                            InkWell(
                              onTap: () async {
                                final Uri? uri =
                                    Uri.tryParse(widget.info.notesUrl);
                                if (uri == null) return;
                                final bool ok = await launchUrl(
                                  uri,
                                  mode: LaunchMode.externalApplication,
                                );
                                if (!ok) {
                                  AppLog.instance.warn(
                                    'update',
                                    '打开完整更新说明失败',
                                  );
                                }
                              },
                              borderRadius: BorderRadius.circular(6),
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 4),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      strings.t('upd_notes_full'),
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: _kAccent,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const Icon(
                                      Icons.open_in_new_rounded,
                                      size: 13,
                                      color: _kAccent,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ],
                        if (_phase == _DownloadPhase.downloading) ...[
                          const SizedBox(height: 16),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                              value: (_stage == 'download' && _total > 0)
                                  ? _progress
                                  : null,
                              minHeight: 8,
                              backgroundColor:
                                  cs.onSurface.withValues(alpha: 0.12),
                              valueColor:
                                  const AlwaysStoppedAnimation<Color>(_kAccent),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  _stage == 'probe'
                                      ? strings.t('upd_probing')
                                      : _stage == 'verify'
                                          ? strings.t('upd_verifying')
                                          : _stage == 'install'
                                              ? strings.t('upd_installing')
                                              : (_total > 0
                                                  ? strings.t(
                                                      'upd_downloading',
                                                      <String, String>{
                                                        'percent': percent,
                                                      },
                                                    )
                                                  : strings.t(
                                                      'upd_downloading',
                                                      <String, String>{
                                                        'percent': '…',
                                                      },
                                                    )),
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: cs.onSurface.withValues(alpha: 0.7),
                                  ),
                                ),
                              ),
                              if (_total > 0)
                                Text(
                                  '${_formatBytes(_received)} / ${_formatBytes(_total)}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: cs.onSurface.withValues(alpha: 0.5),
                                  ),
                                ),
                            ],
                          ),
                        ],
                        if (_phase == _DownloadPhase.ready) ...[
                          const SizedBox(height: 14),
                          Text(
                            _busy
                                ? strings.t('upd_installing')
                                : strings.t('upd_ready_hint'),
                            style: TextStyle(
                              fontSize: 12.5,
                              color: cs.onSurface.withValues(alpha: 0.75),
                            ),
                          ),
                        ],
                        if (_phase == _DownloadPhase.error) ...[
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Icon(Icons.error_outline_rounded,
                                  size: 16, color: Colors.redAccent.shade200),
                              const SizedBox(width: 7),
                              Expanded(
                                child: Text(
                                  strings.t(_errorKey ?? 'upd_download_error'),
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    height: 1.45,
                                    color: Colors.redAccent,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                        if (_needPermission) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.orange.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.lock_open_rounded,
                                    size: 16, color: Colors.orange),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    strings.t('upd_permission'),
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      height: 1.45,
                                      color:
                                          cs.onSurface.withValues(alpha: 0.82),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (!widget.info.forceUpdate &&
                        _phase != _DownloadPhase.downloading)
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(true),
                        child: Text(
                          strings.t('upd_later'),
                          style: TextStyle(
                            color: cs.onSurface.withValues(alpha: 0.6),
                          ),
                        ),
                      ),
                    if (_phase == _DownloadPhase.downloading)
                      TextButton(
                        onPressed: _cancelDownload,
                        child: Text(strings.t('upd_cancel')),
                      ),
                    if (_phase == _DownloadPhase.error)
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: _kAccent,
                          foregroundColor: const Color(0xFF06281F),
                        ),
                        onPressed: _startDownload,
                        child: Text(strings.t('upd_retry')),
                      ),
                    if (_phase == _DownloadPhase.idle)
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: _kAccent,
                          foregroundColor: const Color(0xFF06281F),
                        ),
                        onPressed: _startDownload,
                        child: Text(
                          widget.info.important
                              ? strings.t('upd_update_now')
                              : strings.t('upd_download'),
                        ),
                      ),
                    if (_phase == _DownloadPhase.ready)
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: _kAccent,
                          foregroundColor: const Color(0xFF06281F),
                        ),
                        onPressed: _busy ? null : _install,
                        child: Text(strings.t('upd_install')),
                      ),
                    if (_needPermission && _phase == _DownloadPhase.ready)
                      Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: TextButton(
                          onPressed: () =>
                              _installer.openUnknownSourcesSettings(),
                          child: Text(strings.t('upd_open_settings')),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 启动静默检测：挂在主页外层，仅在自分发渠道、用户已同意隐私政策、
/// 开启自动检查且当天还没检查过时运行；有新版（且未被“以后再说”跳过）才弹窗。
class UpdateGate extends StatefulWidget {
  final Widget child;

  const UpdateGate({super.key, required this.child});

  @override
  State<UpdateGate> createState() => _UpdateGateState();
}

class _UpdateGateState extends State<UpdateGate> {
  bool _ran = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _silentCheck());
  }

  Future<void> _silentCheck() async {
    if (_ran) return;
    _ran = true;

    if (UpdateChannel.isStore) return;
    const prefs = AppUpdateService.prefs;
    // “启动时自动检查”是用户自己的开关，关掉就联网都不查，重要版本也一样。
    if (!await prefs.autoCheckEnabled()) return;

    // 让首屏渲染和隐私同意后的素材同步先跑，避免抢启动资源。
    await Future<void>.delayed(const Duration(seconds: 6));
    if (!mounted) return;

    final result = await AppUpdateService.instance.check();
    if (!mounted || result.status != UpdateStatus.available) return;
    final info = result.info;
    if (info == null) return;

    // 重大版本：每次启动都主动弹，不受“今天已弹过”“以后再说”限制；
    // 但仍然允许点“以后再说”，绝不强制安装。
    if (!info.important && !info.forceUpdate) {
      if (!await prefs.claimSilentCheckToday()) return;
      final skipped = await prefs.snoozedToday(info.versionCode);
      if (skipped) return;
      if (!mounted) return;
    }

    final later = await showUpdateDialog(context, info: info);
    if (later == true && !info.forceUpdate) {
      // 只压今天：明天首次打开会再提醒；重大版本下次启动会重新弹。
      await prefs.snoozeToday(info.versionCode);
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
