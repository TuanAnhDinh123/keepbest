import 'package:keepbest/core/grouping/resolved_group.dart';
import 'package:sqflite/sqflite.dart';

/// Nơi lưu bền các nhóm người dùng đã xử lý.
///
/// Đây là quyết định của người dùng, không tính lại được, nên nằm ở file riêng
/// với cache phân tích ảnh: xóa cache không làm mất dữ liệu này.
abstract interface class ResolvedStore {
  /// Các nhóm đã xử lý, mới nhất trước.
  Future<List<ResolvedGroup>> load();

  /// Lưu các quyết định mới, gộp với nhóm cũ có chung ảnh. Lỗi thì không lưu
  /// quyết định nào.
  Future<void> add(List<GroupResolution> resolutions);

  Future<void> remove(int groupId);
}

class SqliteResolvedStore implements ResolvedStore {
  SqliteResolvedStore({this.factory, this.path = 'resolved_groups.db'});

  static const _groups = 'resolved_groups';
  static const _photos = 'kept_photos';

  /// Để `null` thì dùng SQLite của điện thoại; test truyền bản chạy trên PC.
  final DatabaseFactory? factory;
  final String path;

  Future<Database>? _database;

  Future<Database> _open() async {
    try {
      return await (_database ??= (factory ?? databaseFactory).openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, _) async {
            await db.execute('''
              CREATE TABLE $_groups (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                resolved_at INTEGER NOT NULL,
                deleted_count INTEGER NOT NULL
              )
            ''');
            await db.execute('''
              CREATE TABLE $_photos (
                photo_id TEXT PRIMARY KEY,
                group_id INTEGER NOT NULL
              )
            ''');
            await db.execute(
              'CREATE INDEX kept_photos_group ON $_photos (group_id)',
            );
          },
        ),
      ));
    } catch (_) {
      _database = null; // lần sau thử mở lại
      rethrow;
    }
  }

  @override
  Future<List<ResolvedGroup>> load() async =>
      (await _open()).transaction(_read);

  Future<List<ResolvedGroup>> _read(Transaction txn) async {
    final keptIds = <int, Set<String>>{};
    for (final row in await txn.query(_photos, orderBy: 'rowid')) {
      keptIds
          .putIfAbsent(row['group_id'] as int, () => {})
          .add(row['photo_id'] as String);
    }
    return [
      for (final row in await txn.query(_groups, orderBy: 'id DESC'))
        ResolvedGroup(
          id: row['id'] as int,
          resolvedAt: DateTime.fromMillisecondsSinceEpoch(
            row['resolved_at'] as int,
          ),
          keptIds: keptIds[row['id']] ?? const {},
          deletedCount: row['deleted_count'] as int,
        ),
    ];
  }

  @override
  Future<void> add(List<GroupResolution> resolutions) async {
    if (resolutions.isEmpty) return;
    await (await _open()).transaction((txn) async {
      final byPhoto = <String, ResolvedGroup>{
        for (final group in await _read(txn))
          for (final id in group.keptIds) id: group,
      };
      final now = DateTime.now();
      for (final resolution in resolutions) {
        final overlapping = <ResolvedGroup>{
          for (final id in resolution.keptIds) ?byPhoto[id],
          for (final id in resolution.deletedIds) ?byPhoto[id],
        };
        for (final group in overlapping) {
          await _delete(txn, group.id);
          group.keptIds.forEach(byPhoto.remove);
        }

        final merged = mergeResolution(overlapping, resolution);
        final id = await txn.insert(_groups, {
          'resolved_at': now.millisecondsSinceEpoch,
          'deleted_count': merged.deletedCount,
        });
        final batch = txn.batch();
        final group = ResolvedGroup(
          id: id,
          resolvedAt: now,
          keptIds: merged.keptIds,
          deletedCount: merged.deletedCount,
        );
        for (final photoId in merged.keptIds) {
          batch.insert(_photos, {'photo_id': photoId, 'group_id': id});
          byPhoto[photoId] = group;
        }
        await batch.commit(noResult: true);
      }
    });
  }

  @override
  Future<void> remove(int groupId) async =>
      (await _open()).transaction((txn) => _delete(txn, groupId));

  static Future<void> _delete(Transaction txn, int groupId) async {
    await txn.delete(_photos, where: 'group_id = ?', whereArgs: [groupId]);
    await txn.delete(_groups, where: 'id = ?', whereArgs: [groupId]);
  }

  Future<void> close() async {
    final database = _database;
    _database = null;
    await (await database)?.close();
  }
}
