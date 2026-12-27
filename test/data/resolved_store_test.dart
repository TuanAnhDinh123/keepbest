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

  test('bỏ một nhóm thì các nhóm khác còn nguyên', () async {
    await store.add([
      const GroupResolution(keptIds: {'a'}),
      const GroupResolution(keptIds: {'b'}),
    ]);
    await store.remove((await store.load()).first.id);
    expect((await store.load()).single.keptIds, {'a'});
  });
}
