import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'app_log.dart';

/// 单张裁剪后壁纸的体积上限：25MB。
///
/// 裁剪页输出的是 PNG，极端情况下一张照片能压出几十 MB；横/竖各 20 张
/// 再乘以这个体积会吃掉几百 MB 存储。超过上限直接拒绝写入并提示用户。
const int kMaxWallpaperImageBytes = 25 * 1024 * 1024;

/// 壁纸目录与自定义壁纸管理服务。
///
/// - v1.27 起移除全部内置位图壁纸，天气背景改为程序动态绘制
///   因此这里只管理用户自定义照片。
/// - 自定义壁纸按横/竖屏建立独立文件夹，各最多 20 张、单张不超过
///   [kMaxWallpaperImageBytes]。
/// - 启动时按设置里的引用清单清理“孤儿文件”（裁剪后没存进设置、删设置项时
///   文件删除失败等情况留下的图），避免长期占空间。
class WallpaperStorageService {
  static const int maxCustomPerOrientation = 20;

  /// 测试用：覆盖文档目录（生产环境为 null，走 path_provider）。
  @visibleForTesting
  static Directory? debugDocumentsOverride;

  static bool isAssetPath(String path) => path.startsWith('assets/');

  static Future<Directory> _documentsDir() async {
    final Directory? override = debugDocumentsOverride;
    if (override != null) return override;
    return getApplicationDocumentsDirectory();
  }

  /// 获取或创建横/竖屏自定义壁纸目录。
  static Future<Directory> ensureFolder({required bool landscape}) async {
    final base = await _documentsDir();
    final sub = landscape ? 'landscape' : 'portrait';
    final dir = Directory('${base.path}/wallpapers/$sub');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// 将裁剪后的图片字节写入对应方向文件夹，返回绝对路径。
  ///
  /// 自 b169 起裁剪页输出 JPEG（照片类内容用 PNG 体积大 3–5 倍），因此落盘
  /// 扩展名是 `.jpg`；老的 `.png` 壁纸仍然照常读取，孤儿清理也认得。
  /// 超过 [kMaxWallpaperImageBytes] 时抛 [WallpaperTooLargeException]，
  /// 调用方应提示用户换一张或降低复杂度；不会先写半个大文件再删。
  static Future<String> saveCroppedImage({
    required Uint8List bytes,
    required bool landscape,
  }) async {
    if (bytes.lengthInBytes > kMaxWallpaperImageBytes) {
      throw WallpaperTooLargeException(bytes.lengthInBytes);
    }
    final dir = await ensureFolder(landscape: landscape);
    final ts = DateTime.now().millisecondsSinceEpoch;
    final file = File('${dir.path}/wp_${landscape ? 'land' : 'port'}_$ts.jpg');
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }

  /// 自定义壁纸当前占用的总字节数（横屏 + 竖屏目录）。
  ///
  /// 只统计本服务自己生成的 `wp_*` 文件，用于在设置页显示“已用 XX MB”，
  /// 让用户知道壁纸到底吃掉了多少空间。
  static Future<int> usageBytes() async {
    var total = 0;
    try {
      for (final bool landscape in <bool>[true, false]) {
        final dir = await ensureFolder(landscape: landscape);
        if (!await dir.exists()) continue;
        for (final FileSystemEntity entity in dir.listSync()) {
          if (entity is! File) continue;
          final String name = entity.uri.pathSegments.last;
          if (!name.startsWith('wp_')) continue;
          try {
            total += entity.lengthSync();
          } catch (_) {
            // 单个文件读不到大小就当 0，不影响总数展示。
          }
        }
      }
    } catch (e) {
      AppLog.instance.warn('wallpaper', '统计壁纸占用失败', e);
    }
    return total;
  }

  /// 删除单张自定义壁纸文件（内置资源不会被删除）。
  static Future<void> deleteCustomFile(String path) async {
    if (isAssetPath(path)) return;
    try {
      final f = File(path);
      if (await f.exists()) {
        await f.delete();
      }
    } catch (e) {
      // 删除失败不阻断设置更新；残留文件会在下次启动的孤儿清理中重试。
      AppLog.instance.warn('wallpaper', '删除壁纸文件失败：$path', e);
    }
  }

  /// 清理未被设置引用的孤儿壁纸与临时文件。
  ///
  /// - [referencedLandscape]/[referencedPortrait] 是设置里仍在轮播的绝对路径；
  /// - 只删本服务自己生成的 `wp_*.png` 与残留临时文件（`*.tmp`/`*.part`），
  ///   目录里若有用户/其他来源的文件一律不碰；
  /// - 内置 `assets/` 路径不在文件系统，无需参与。
  ///
  /// 返回被清理的文件数，便于测试与诊断日志。
  static Future<int> pruneOrphanFiles({
    required Set<String> referencedLandscape,
    required Set<String> referencedPortrait,
  }) async {
    var removed = 0;
    try {
      for (final bool landscape in <bool>[true, false]) {
        final dir = await ensureFolder(landscape: landscape);
        final referenced = landscape
            ? referencedLandscape
            : referencedPortrait;
        if (!await dir.exists()) continue;
        final List<FileSystemEntity> entries = dir.listSync();
        for (final entity in entries) {
          if (entity is! File) continue;
          final name = entity.uri.pathSegments.last;
          final bool owned = name.startsWith('wp_') &&
              (name.endsWith('.png') ||
                  name.endsWith('.jpg') ||
                  name.endsWith('.jpeg') ||
                  name.endsWith('.webp'));
          final bool temp = name.endsWith('.tmp') || name.endsWith('.part');
          if (!owned && !temp) continue;
          // 路径规范化后再比对，避免相对/绝对写法不同导致误删正在用的图。
          final String normalized = File(entity.path).absolute.path;
          final bool stillReferenced = referenced.any(
            (p) => !isAssetPath(p) && File(p).absolute.path == normalized,
          );
          if (stillReferenced) continue;
          try {
            await entity.delete();
            removed++;
          } catch (e) {
            AppLog.instance.warn('wallpaper', '清理孤儿壁纸失败：${entity.path}', e);
          }
        }
      }
      if (removed > 0) {
        AppLog.instance.info('wallpaper', '启动清理未引用壁纸 $removed 张');
      }
    } catch (e) {
      AppLog.instance.warn('wallpaper', '孤儿壁纸清理中断', e);
    }
    return removed;
  }

  /// 解析当前屏幕方向实际用于轮播的壁纸列表。
  static List<String> resolvePlaylist({
    required bool isLandscape,
    required List<String> landscapeCustom,
    required List<String> portraitCustom,
    List<String> legacyPaths = const [],
  }) {
    final list = <String>[];
    final custom = isLandscape ? landscapeCustom : portraitCustom;
    for (final p in custom) {
      if (p.trim().isNotEmpty) list.add(p);
    }
    if (list.isEmpty && legacyPaths.isNotEmpty) {
      list.addAll(legacyPaths.where((p) => p.trim().isNotEmpty));
    }
    return list;
  }
}

/// 壁纸裁剪结果超过体积上限。
class WallpaperTooLargeException implements Exception {
  final int byteLength;
  const WallpaperTooLargeException(this.byteLength);

  @override
  String toString() => 'WallpaperTooLargeException($byteLength bytes)';
}
