import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:oled_landscape_clock/services/wallpaper_storage_service.dart';

void main() {
  late Directory docs;

  setUp(() {
    docs = Directory.systemTemp.createTempSync('wp_storage_test');
    WallpaperStorageService.debugDocumentsOverride = docs;
  });

  tearDown(() {
    WallpaperStorageService.debugDocumentsOverride = null;
    if (docs.existsSync()) docs.deleteSync(recursive: true);
  });

  test('保存壁纸返回 wp_ 前缀路径，超大图直接拒绝且不落文件', () async {
    final bytes = Uint8List.fromList(List<int>.filled(1024, 7));
    final path = await WallpaperStorageService.saveCroppedImage(
      bytes: bytes,
      landscape: true,
    );
    expect(File(path).existsSync(), isTrue);
    expect(path.contains('wp_land_'), isTrue);
    expect(path.endsWith('.jpg'), isTrue, reason: 'b169 起裁剪结果按 JPEG 落盘');

    final huge = Uint8List(25 * 1024 * 1024 + 1);
    expect(
      () => WallpaperStorageService.saveCroppedImage(
        bytes: huge,
        landscape: false,
      ),
      throwsA(isA<WallpaperTooLargeException>()),
    );
    final portDir = await WallpaperStorageService.ensureFolder(
      landscape: false,
    );
    expect(portDir.listSync().whereType<File>(), isEmpty,
        reason: '被拒绝的大图不能先写一半留在目录里');
  });

  test('孤儿清理：设置仍引用的保留，未引用的 wp_ 文件和临时文件删除', () async {
    final land = await WallpaperStorageService.ensureFolder(landscape: true);
    final keep = File('${land.path}/wp_land_keep.png')
      ..writeAsBytesSync(<int>[1, 2, 3]);
    final orphan = File('${land.path}/wp_land_orphan.png')
      ..writeAsBytesSync(<int>[4, 5, 6]);
    final temp = File('${land.path}/wp_land_x.png.tmp')
      ..writeAsBytesSync(<int>[0]);
    // 非本服务命名的用户文件不碰。
    final foreign = File('${land.path}/my_photo.png')
      ..writeAsBytesSync(<int>[9]);

    final removed = await WallpaperStorageService.pruneOrphanFiles(
      referencedLandscape: <String>{keep.path},
      referencedPortrait: <String>{},
    );

    expect(removed, 2, reason: '孤儿 png 与 tmp 各一个');
    expect(keep.existsSync(), isTrue);
    expect(orphan.existsSync(), isFalse);
    expect(temp.existsSync(), isFalse);
    expect(foreign.existsSync(), isTrue, reason: '非 wp_ 前缀文件不能误删');
  });

  test('内置 assets 路径不参与文件比对，也不会被删', () async {
    final removed = await WallpaperStorageService.pruneOrphanFiles(
      referencedLandscape: <String>{'assets/images/a.png'},
      referencedPortrait: <String>{},
    );
    expect(removed, 0);
  });

  test('壁纸占用只统计自己的 wp_ 文件，外来文件不计入', () async {
    final land = await WallpaperStorageService.ensureFolder(landscape: true);
    final port = await WallpaperStorageService.ensureFolder(landscape: false);
    File('${land.path}/wp_land_a.jpg')
        .writeAsBytesSync(Uint8List.fromList(List<int>.filled(1000, 1)));
    File('${port.path}/wp_port_b.jpg')
        .writeAsBytesSync(Uint8List.fromList(List<int>.filled(500, 1)));
    File('${land.path}/my_own_photo.jpg')
        .writeAsBytesSync(Uint8List.fromList(List<int>.filled(4096, 1)));

    final int used = await WallpaperStorageService.usageBytes();
    expect(used, 1500, reason: '只算 wp_ 前缀的 1000+500，外来大图不含在内');
  });
}
