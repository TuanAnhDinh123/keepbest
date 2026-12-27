import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:keepbest/core/analysis/photo_analysis.dart';
import 'package:keepbest/core/photo_info.dart';
import 'package:keepbest/data/analysis_cache.dart';
import 'package:keepbest/data/library_scanner.dart';
import 'package:keepbest/data/photo_library.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../fake_photo_library.dart';

PhotoInfo photo(String id, {int modifiedAt = 1, bool isFavorite = false}) =>
    PhotoInfo(
      id: id,
      takenAt: DateTime(2026),
      width: 100,
      height: 100,
      modifiedAt: modifiedAt,
      isFavorite: isFavorite,
    );

List<PhotoInfo> photos(int count) => [
  for (var i = 0; i < count; i++) photo('$i'),
];

/// Cache luôn lỗi, như khi máy hết bộ nhớ.
class BrokenCache implements AnalysisCache {
  @override
  Future<Map<String, PhotoRecord>> find(List<PhotoInfo> photos) =>
      throw StateError('hỏng');
  @override
  Future<void> save(Map<PhotoInfo, PhotoRecord> records) =>
      throw StateError('hỏng');
  @override
  Future<void> removeMissing(Set<String> libraryIds) =>
      throw StateError('hỏng');
}

void main() {
  late Directory directory;
  late SqliteAnalysisCache cache;
  late FakePhotoLibrary library;

  SqliteAnalysisCache openCache({int version = 1}) => SqliteAnalysisCache(
    factory: databaseFactoryFfi,
    path: '${directory.path}/cache.db',
    version: version,
  );

  /// Đóng rồi mở lại file database, giống như tắt app và mở lại.
  Future<void> restartApp({int version = 1}) async {
    await cache.close();
    cache = openCache(version: version);
  }

  /// Quét và trả về id các ảnh đã phải phân tích trong lần quét này.
  Future<List<String>> scan({int? stopAt, AnalysisCache? using}) async {
    library.analyzedIds.clear();
    var done = 0;
    await LibraryScanner(library, using ?? cache).scan(
      fullAccess: library.access == PhotoAccess.full,
      shouldStop: () => stopAt != null && done >= stopAt,
      onProgress: (value, _) => done = value,
    );
    return [...library.analyzedIds];
  }

  Future<Set<String>> cachedIds(List<PhotoInfo> photos) async =>
      (await cache.find(photos)).keys.toSet();

  setUp(() {
    sqfliteFfiInit();
    directory = Directory.systemTemp.createTempSync('keepbest_test');
    cache = openCache();
    library = FakePhotoLibrary(photos: photos(3));
  });

  tearDown(() async {
    await cache.close();
    directory.deleteSync(recursive: true);
  });

  test('lưu đủ các chỉ số, kể cả hash âm, và còn nguyên khi mở lại', () async {
    final record = (
      analysis: const PhotoAnalysis(
        hash: -1 << 63,
        sharpness: 12.5,
        brightness: 100,
        regionSharpness: 7.5,
        contrast: 30,
        highlight: 200,
      ),
      fileSize: 5000000000,
    );
    await cache.save({photo('a'): record});
    await restartApp();

    final found = (await cache.find([photo('a')]))['a']!;
    expect(found.analysis.hash, -1 << 63);
    expect(found.analysis.sharpness, 12.5);
    expect(found.analysis.brightness, 100);
    expect(found.analysis.regionSharpness, 7.5);
    expect(found.analysis.contrast, 30);
    expect(found.analysis.highlight, 200);
    expect(found.fileSize, 5000000000);
  });

  test('cache của bản app cũ: nâng cấp được rồi phân tích lại', () async {
    await cache.close();
    final old = await databaseFactoryFfi.openDatabase(
      '${directory.path}/cache.db',
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, _) => db.execute(
          'CREATE TABLE photo_analysis (id TEXT PRIMARY KEY, '
          'modified_at INTEGER NOT NULL, version INTEGER NOT NULL, '
          'hash INTEGER NOT NULL, sharpness REAL NOT NULL, '
          'brightness REAL NOT NULL, file_size INTEGER NOT NULL)',
        ),
      ),
    );
    await old.insert('photo_analysis', {
      'id': '0',
      'modified_at': 1,
      'version': 1,
      'hash': 0,
      'sharpness': 0,
      'brightness': 0,
      'file_size': 1,
    });
    await old.close();
    cache = openCache();

    expect(await scan(), ['0', '1', '2']);
    expect(await scan(), isEmpty);
  });

  test('ảnh mới: lần sau chỉ phân tích ảnh vừa thêm', () async {
    expect(await scan(), ['0', '1', '2']);
    await restartApp();
    expect(await scan(), isEmpty);

    library.photos = [photo('new'), ...library.photos];
    expect(await scan(), ['new']);
  });

  test('ảnh đã sửa: phân tích lại đúng ảnh đó', () async {
    await scan();
    library.photos = [photo('0'), photo('1', modifiedAt: 2), photo('2')];
    expect(await scan(), ['1']);
    expect(await scan(), isEmpty);
  });

  test('đổi phiên bản thuật toán: phân tích lại tất cả', () async {
    await scan();
    await restartApp(version: 2);
    expect(await scan(), ['0', '1', '2']);
    expect(await scan(), isEmpty);
  });

  test('trạng thái yêu thích luôn đọc mới từ thư viện', () async {
    await scan();
    library.photos = [photo('0', isFavorite: true), photo('1')];
    final result = await LibraryScanner(
      library,
      cache,
    ).scan(fullAccess: true, shouldStop: () => false, onProgress: (_, _) {});
    expect([for (final p in result) p.isFavorite], [true, false]);
    expect([for (final p in result) p.hash], [0, 0]);
  });

  group('ảnh đã xóa khỏi thư viện', () {
    final all = photos(3);

    setUp(() async {
      await scan();
      library.photos = [all.first];
    });

    test('bị xóa khỏi cache khi có đủ quyền và đủ danh sách', () async {
      await scan();
      expect(await cachedIds(all), {'0'});
    });

    test('giữ cache khi chỉ được xem một phần ảnh', () async {
      library.access = PhotoAccess.limited;
      await scan();
      expect(await cachedIds(all), {'0', '1', '2'});
    });

    test('giữ cache khi danh sách lấy về bị thiếu', () async {
      library.reportedCount = 3;
      await scan();
      expect(await cachedIds(all), {'0', '1', '2'});
    });

    test('giữ cache khi thư viện trả về rỗng', () async {
      library.photos = [];
      await scan();
      expect(await cachedIds(all), {'0', '1', '2'});
    });
  });

  test('dừng giữa chừng: lần sau quét tiếp phần còn lại', () async {
    library.photos = photos(45);
    expect(await scan(stopAt: 20), hasLength(20));
    await restartApp();
    expect(await scan(), [for (var i = 20; i < 45; i++) '$i']);
    expect(await scan(), isEmpty);
  });

  test('thư viện lớn: đọc theo trang, không sót ảnh nào', () async {
    library.photos = photos(1201);
    expect(await scan(), hasLength(1201));
    expect(library.pageSizes, [500, 500, 201]);
    expect(await cachedIds(library.photos), hasLength(1201));
  });

  test('ảnh lỗi: bỏ qua, quét tiếp và thử lại ở lần sau', () async {
    library = FakePhotoLibrary(photos: photos(3), unreadableIds: {'1'});
    expect(await scan(), ['0', '1', '2']);
    expect(await scan(), ['1']);
  });

  test('cache hỏng thì vẫn quét được', () async {
    expect(await scan(using: BrokenCache()), ['0', '1', '2']);
  });
}
