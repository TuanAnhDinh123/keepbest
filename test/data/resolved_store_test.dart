import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:keepbest/core/grouping/resolved_group.dart';
import 'package:keepbest/data/analysis_cache.dart';
import 'package:keepbest/data/resolved_store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory directory;
  late SqliteResolvedStore store;

  SqliteResolvedStore openStore() => SqliteResolvedStore(
    factory: databaseFactoryFfi,
    path: '${directory.path}/resolved.db',
  );

  setUp(() {
    sqfliteFfiInit();
    directory = Directory.systemTemp.createTempSync('keepbest_resolved');
    store = openStore();
  });

  tearDown(() async {
    await store.close();
    directory.deleteSync(recursive: true);
  });

  test('mở lại app vẫn còn, mới nhất trước, kể cả nhóm đã xóa hết', () async {
    await store.add([
      const GroupResolution(keptIds: {'a', 'b'}, deletedIds: {'c'}),
      const GroupResolution(keptIds: {}, deletedIds: {'x', 'y'}),
    ]);
    await store.close();
    store = openStore();

    final [emptied, kept] = await store.load();
    expect(emptied.keptIds, isEmpty);
    expect(emptied.deletedCount, 2);
    expect(kept.keptIds, {'a', 'b'});
    expect(kept.deletedCount, 1);
    expect(DateTime.now().difference(kept.resolvedAt).inMinutes, 0);
  });

  test('xóa file cache phân tích không làm mất nhóm đã xử lý', () async {
    final cachePath = '${directory.path}/cache.db';
    final cache = SqliteAnalysisCache(
      factory: databaseFactoryFfi,
      path: cachePath,
    );
    await cache.find(const []);
    await cache.removeMissing({});
    await store.add([
      const GroupResolution(keptIds: {'a'}),
    ]);
    await cache.close();
    await databaseFactoryFfi.deleteDatabase(cachePath);

    expect((await store.load()).single.keptIds, {'a'});
    // Hai nơi lưu mặc định phải là hai file khác nhau.
    expect(SqliteResolvedStore().path, isNot(SqliteAnalysisCache().path));
  });

  test('xử lý lại nhóm cũ thì gộp, không tạo nhóm trùng', () async {
    await store.add([
      const GroupResolution(keptIds: {'a', 'b'}, deletedIds: {'c'}),
      const GroupResolution(keptIds: {'z'}),
    ]);
    await store.add([
      const GroupResolution(keptIds: {'new'}, deletedIds: {'a'}),
    ]);

    final [merged, other] = await store.load();
    expect(merged.keptIds, {'b', 'new'});
    expect(merged.deletedCount, 2);
    expect(other.keptIds, {'z'});
  });

  test('ảnh lẻ đã giữ: còn khi mở lại app, bỏ được từng ảnh', () async {
    await store.keepSingles({'a', 'b'});
    await store.keepSingles({'c'});
    await store.close();
    store = openStore();
    expect(await store.loadKeptSingles(), {'a', 'b', 'c'});
    expect((await store.loadKeptSingles()).first, 'c');
    expect(await store.load(), isEmpty);

    await store.removeKeptSingles({'a', 'c'});
    expect(await store.loadKeptSingles(), {'b'});
  });

  test('ảnh lẻ vào nhóm đã xử lý thì chỉ còn nằm ở nhóm', () async {
    await store.keepSingles({'a', 'b', 'c'});
    await store.add([
      const GroupResolution(keptIds: {'a'}, deletedIds: {'b'}),
    ]);
    expect(await store.loadKeptSingles(), {'c'});
  });

  test('nâng cấp từ bản app cũ: các nhóm đã xử lý còn nguyên', () async {
    final old = await databaseFactoryFfi.openDatabase(
      '${directory.path}/resolved.db',
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, _) async {
          await db.execute(
            'CREATE TABLE resolved_groups (id INTEGER PRIMARY KEY '
            'AUTOINCREMENT, resolved_at INTEGER NOT NULL, '
            'deleted_count INTEGER NOT NULL)',
          );
          await db.execute(
            'CREATE TABLE kept_photos (photo_id TEXT PRIMARY KEY, '
            'group_id INTEGER NOT NULL)',
          );
        },
      ),
    );
    await old.insert('resolved_groups', {
      'id': 1,
      'resolved_at': 0,
      'deleted_count': 2,
    });
    await old.insert('kept_photos', {'photo_id': 'a', 'group_id': 1});
    await old.close();

    expect((await store.load()).single.keptIds, {'a'});
    await store.keepSingles({'b'});
    expect(await store.loadKeptSingles(), {'b'});
  });

  test('bỏ một nhóm thì các nhóm khác còn nguyên', () async {
    await store.add([
      const GroupResolution(keptIds: {'a'}),
      const GroupResolution(keptIds: {'b'}),
    ]);
    await store.remove((await store.load()).first.id);
    expect((await store.load()).single.keptIds, {'a'});
  });
}
