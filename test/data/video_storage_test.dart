import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keepbest/core/photo_info.dart';
import 'package:keepbest/core/videos/video_info.dart';
import 'package:keepbest/data/analysis_cache.dart';
import 'package:keepbest/data/file_hasher.dart';
import 'package:keepbest/data/resolved_store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

VideoInfo video(String id, {int modifiedAt = 1, int size = 5, String? hash}) =>
    VideoInfo(
      id: id,
      takenAt: DateTime(2026),
      modifiedAt: modifiedAt,
      fileSize: size,
      hash: hash,
    );

void main() {
  late Directory directory;
  late SqliteAnalysisCache cache;
  late SqliteResolvedStore store;

  void open() {
    cache = SqliteAnalysisCache(
      factory: databaseFactoryFfi,
      path: '${directory.path}/cache.db',
      version: 1,
    );
    store = SqliteResolvedStore(
      factory: databaseFactoryFfi,
      path: '${directory.path}/resolved.db',
    );
  }

  Future<void> restartApp() async {
    await cache.close();
    await store.close();
    open();
  }

  /// Tạo database như bản app trước khi có phần Clip.
  Future<void> createOld(String name, List<String> statements) async {
    final db = await databaseFactoryFfi.openDatabase(
      '${directory.path}/$name',
      options: OpenDatabaseOptions(
        version: 2,
        onCreate: (db, _) async {
          for (final statement in statements) {
            await db.execute(statement);
          }
        },
      ),
    );
    await db.close();
  }

  setUp(() {
    sqfliteFfiInit();
    directory = Directory.systemTemp.createTempSync('keepbest_video');
    open();
  });

  tearDown(() async {
    await cache.close();
    await store.close();
    directory.deleteSync(recursive: true);
  });

  test(
    'cache nhớ dung lượng và hash, clip đã sửa thì không dùng lại',
    () async {
      await cache.saveVideos([
        video('a', size: 5000000000, hash: 'x'),
        video('b'),
      ]);
      await restartApp();
      final found = await cache.findVideos([
        video('a'),
        video('b'),
        video('new'),
      ]);
      expect(found, {
        'a': (fileSize: 5000000000, hash: 'x'),
        'b': (fileSize: 5, hash: null),
      });
      expect(await cache.findVideos([video('a', modifiedAt: 2)]), isEmpty);

      await cache.removeMissingVideos({'b'});
      expect((await cache.findVideos([video('a'), video('b')])).keys, ['b']);
    },
  );

  test('nâng cấp: kết quả phân tích ảnh cũ còn nguyên', () async {
    await createOld('cache.db', [
      'CREATE TABLE photo_analysis (id TEXT PRIMARY KEY, '
          'modified_at INTEGER NOT NULL, version INTEGER NOT NULL, '
          'hash INTEGER NOT NULL, sharpness REAL NOT NULL, '
          'brightness REAL NOT NULL, region_sharpness REAL, '
          'contrast REAL NOT NULL, highlight REAL NOT NULL, '
          'file_size INTEGER NOT NULL)',
      "INSERT INTO photo_analysis VALUES ('p', 1, 1, 7, 1, 1, 1, 1, 1, 9)",
    ]);
    final photo = PhotoInfo(
      id: 'p',
      takenAt: DateTime(2026),
      width: 1,
      height: 1,
      modifiedAt: 1,
    );
    expect((await cache.find([photo]))['p']!.fileSize, 9);
    await cache.saveVideos([video('a')]);
    expect(await cache.findVideos([video('a')]), hasLength(1));
  });

  test('nâng cấp: quyết định giữ ảnh cũ còn nguyên', () async {
    await createOld('resolved.db', [
      'CREATE TABLE resolved_groups (id INTEGER PRIMARY KEY AUTOINCREMENT, '
          'resolved_at INTEGER NOT NULL, deleted_count INTEGER NOT NULL)',
      'CREATE TABLE kept_photos (photo_id TEXT PRIMARY KEY, '
          'group_id INTEGER NOT NULL)',
      'CREATE TABLE kept_singles (photo_id TEXT PRIMARY KEY, '
          'kept_at INTEGER NOT NULL)',
      "INSERT INTO kept_singles VALUES ('s', 1)",
    ]);
    expect(await store.loadKeptSingles(), {'s'});
    await store.keepVideos({'v'});
    expect(await store.loadKeptVideos(), {'v'});
  });

  test('clip đã giữ còn khi mở lại app, tách khỏi ảnh lẻ, bỏ được', () async {
    await store.keepVideos({'a', 'b'});
    await restartApp();
    expect(await store.loadKeptVideos(), {'a', 'b'});
    expect(await store.loadKeptSingles(), isEmpty);
    await store.removeKeptVideos({'a'});
    expect(await store.loadKeptVideos(), {'b'});
  });

  group('hash file', () {
    File write(String name, Uint8List bytes) =>
        File('${directory.path}/$name')..writeAsBytesSync(bytes);

    test('đọc hết nội dung: khác một byte cuối là khác hash', () async {
      final bytes = Uint8List(300000);
      final a = write('a', bytes);
      final b = write('b', bytes);
      final c = write('c', Uint8List.fromList(bytes)..last = 1);
      final hash = await hashFile(a.path);
      expect(hash, sha256.convert(bytes).toString());
      expect(await hashFile(b.path), hash);
      expect(await hashFile(c.path), isNot(hash));
    });

    test('file không có thì báo lỗi, bị ngừng thì trả về null', () async {
      await expectLater(
        hashFile('${directory.path}/missing'),
        throwsA(isA<FileSystemException>()),
      );
      final big = write('big', Uint8List(64 * 1024 * 1024));
      final cancel = Completer<void>()..complete();
      expect(await hashFile(big.path, cancelled: cancel.future), isNull);
    });
  });
}
