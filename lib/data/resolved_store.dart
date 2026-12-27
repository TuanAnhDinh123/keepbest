import 'package:keepbest/core/grouping/resolved_group.dart';
import 'package:sqflite/sqflite.dart';

/// Nơi lưu bền các nhóm người dùng đã xử lý và các ảnh lẻ đã chọn giữ.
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

  /// Id các ảnh lẻ đã chọn giữ (ở phần dọn ảnh linh tinh), mới nhất trước.
  Future<Set<String>> loadKeptSingles();

  Future<void> keepSingles(Set<String> photoIds);

  Future<void> removeKeptSingles(Set<String> photoIds);
}

/// Nơi lưu bền các clip người dùng đã quyết định giữ.
abstract interface class KeptVideoStore {
  Future<Set<String>> loadKeptVideos();

  Future<void> keepVideos(Set<String> videoIds);

  Future<void> removeKeptVideos(Set<String> videoIds);
}

class SqliteResolvedStore implements ResolvedStore, KeptVideoStore {
  SqliteResolvedStore({this.factory, this.path = 'resolved_groups.db'});

  static const _groups = 'resolved_groups';
  static const _photos = 'kept_photos';
  static const _singles = 'kept_singles';
  static const _videos = 'kept_videos';

  /// Để `null` thì dùng SQLite của điện thoại; test truyền bản chạy trên PC.
  final DatabaseFactory? factory;
  final String path;

  Future<Database>? _database;

  Future<Database> _open() async {
    try {
      return await (_database ??= (factory ?? databaseFactory).openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 3,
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
            await _createSingles(db);
            await _createVideos(db);
          },
          // Chỉ thêm bảng mới, các nhóm đã xử lý phải còn nguyên.
          onUpgrade: (db, oldVersion, _) async {
            if (oldVersion < 2) await _createSingles(db);
            await _createVideos(db);
          },
        ),
      ));
    } catch (_) {
      _database = null; // lần sau thử mở lại
      rethrow;
    }
  }

  static Future<void> _createSingles(Database db) => db.execute(
    'CREATE TABLE $_singles (photo_id TEXT PRIMARY KEY, kept_at INTEGER NOT NULL)',
  );

  static Future<void> _createVideos(Database db) => db.execute(
    'CREATE TABLE $_videos (video_id TEXT PRIMARY KEY, kept_at INTEGER NOT NULL)',
  );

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
        // Mỗi quyết định chỉ nằm một chỗ, để bỏ ở đó là bỏ hẳn.
        for (final photoId in {...merged.keptIds, ...resolution.deletedIds}) {
          batch.delete(_singles, where: 'photo_id = ?', whereArgs: [photoId]);
        }
        await batch.commit(noResult: true);
      }
    });
  }

  @override
  Future<void> remove(int groupId) async =>
      (await _open()).transaction((txn) => _delete(txn, groupId));

  @override
  Future<Set<String>> loadKeptSingles() async => {
    for (final row in await (await _open()).query(
      _singles,
      orderBy: 'kept_at DESC, rowid DESC',
    ))
      row['photo_id'] as String,
  };

  @override
  Future<void> keepSingles(Set<String> photoIds) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final batch = (await _open()).batch();
    for (final id in photoIds) {
      batch.insert(_singles, {
        'photo_id': id,
        'kept_at': now,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }
    await batch.commit(noResult: true);
  }

  @override
  Future<void> removeKeptSingles(Set<String> photoIds) async {
    final batch = (await _open()).batch();
    for (final id in photoIds) {
      batch.delete(_singles, where: 'photo_id = ?', whereArgs: [id]);
    }
    await batch.commit(noResult: true);
  }

  @override
  Future<Set<String>> loadKeptVideos() async => {
    for (final row in await (await _open()).query(_videos))
      row['video_id'] as String,
  };

  @override
  Future<void> keepVideos(Set<String> videoIds) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final batch = (await _open()).batch();
    for (final id in videoIds) {
      batch.insert(_videos, {
        'video_id': id,
        'kept_at': now,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }
    await batch.commit(noResult: true);
  }

  @override
  Future<void> removeKeptVideos(Set<String> videoIds) async {
    final batch = (await _open()).batch();
    for (final id in videoIds) {
      batch.delete(_videos, where: 'video_id = ?', whereArgs: [id]);
    }
    await batch.commit(noResult: true);
  }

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
