import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:image/image.dart' as img;

/// 壁纸落盘的 JPEG 质量。88 是肉眼基本看不出差别、体积又只有 PNG 的
/// 三分之一到五分之一的位置；壁纸是照片类内容，用 PNG 纯属浪费空间。
const int kWallpaperJpegQuality = 88;

/// 在独立 isolate 里把 RGBA 原始像素编码成 JPEG，避免保存时卡住界面。
Uint8List _encodeWallpaperJpeg((Uint8List rgba, int width, int height) args) {
  final img.Image frame = img.Image.fromBytes(
    width: args.$2,
    height: args.$3,
    bytes: args.$1.buffer,
    numChannels: 4,
    order: img.ChannelOrder.rgba,
  );
  return Uint8List.fromList(img.encodeJpg(frame, quality: kWallpaperJpegQuality));
}

/// 纯 Flutter 零原生依赖壁纸裁剪页（支持横屏 16:9 / 竖屏 9:16 比例裁剪）。
class WallpaperCropPage extends StatefulWidget {
  final File imageFile;
  final bool isLandscape;
  final String title;
  final String confirmLabel;
  final String hintText;

  const WallpaperCropPage({
    super.key,
    required this.imageFile,
    required this.isLandscape,
    required this.title,
    required this.confirmLabel,
    required this.hintText,
  });

  @override
  State<WallpaperCropPage> createState() => _WallpaperCropPageState();
}

class _WallpaperCropPageState extends State<WallpaperCropPage> {
  final GlobalKey _cropKey = GlobalKey();
  final TransformationController _transformCtrl = TransformationController();
  bool _saving = false;

  @override
  void dispose() {
    _transformCtrl.dispose();
    super.dispose();
  }

  Future<void> _confirmCrop() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final boundary =
          _cropKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) {
        if (mounted) Navigator.pop(context, null);
        return;
      }
      final double pixelRatio = widget.isLandscape ? 2.4 : 2.2;
      final ui.Image image = await boundary.toImage(pixelRatio: pixelRatio);
      final int width = image.width;
      final int height = image.height;
      final ByteData? raw =
          await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      image.dispose();
      if (raw == null) {
        if (mounted) Navigator.pop(context, null);
        return;
      }
      final Uint8List rgba =
          Uint8List.view(raw.buffer, raw.offsetInBytes, raw.lengthInBytes);
      // 编码放到后台 isolate：2000×1100 的图约 0.2–0.6 秒，不卡界面。
      final Uint8List jpeg = await compute(
        _encodeWallpaperJpeg,
        (rgba, width, height),
      );
      if (!mounted) return;
      Navigator.pop(context, jpeg);
    } catch (_) {
      if (mounted) Navigator.pop(context, null);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final aspect = widget.isLandscape ? (16.0 / 9.0) : (9.0 / 16.0);
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(widget.title, style: const TextStyle(fontSize: 16)),
        actions: [
          TextButton(
            onPressed: _saving ? null : _confirmCrop,
            child: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : Text(
                    widget.confirmLabel,
                    style: const TextStyle(
                      color: Color(0xFF38BDF8),
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                    ),
                  ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: AspectRatio(
                    aspectRatio: aspect,
                    child: Container(
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.72),
                          width: 1.5,
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10.5),
                        child: RepaintBoundary(
                          key: _cropKey,
                          child: ColoredBox(
                            color: Colors.black,
                            child: InteractiveViewer(
                              transformationController: _transformCtrl,
                              minScale: 0.5,
                              maxScale: 6.0,
                              boundaryMargin: const EdgeInsets.all(400),
                              child: Center(
                                child: Image.file(
                                  widget.imageFile,
                                  fit: BoxFit.contain,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 18, left: 20, right: 20),
              child: Text(
                widget.hintText,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.62),
                  fontSize: 13,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
