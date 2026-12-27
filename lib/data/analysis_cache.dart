import 'package:keepbest/core/analysis/photo_analysis.dart';
import 'package:keepbest/core/photo_info.dart';
import 'package:keepbest/core/videos/video_info.dart';
import 'package:sqflite/sqflite.dart';

/// Kết quả phân tích của một ảnh, đủ để không phải đọc lại ảnh đó.
typedef PhotoRecord = ({PhotoAnalysis analysis, int fileSize});

/// Nơi nhớ kết quả phân tích giữa các lần quét.
///
/// Không lưu trạng thái yêu thích: trạng thái này luôn đọc mới từ thư viện.
abstract interface class AnalysisCache {
  /// Kết quả còn dùng được của các ảnh trong [photos], theo id. Ảnh mới, ảnh đã
  /// sửa hoặc kết quả từ phiên bản thuật toán khác thì không có trong map.
  Future<Map<String, PhotoRecord>> find(List<PhotoInfo> photos);

  Future<void> save(Map<PhotoInfo, PhotoRecord> records);

  /// Xóa kết quả của những ảnh không nằm trong [libraryIds].
  Future<void> removeMissing(Set<String> libraryIds);
}

/// Những gì cần nhớ về một clip. [hash] là `null` nếu chưa phải tính.
typedef VideoRecord = ({int fileSize, String? hash});

/// Nơi nhớ dung lượng và hash của clip giữa các lần mở app.
abstract interface class VideoCache {
  /// Kết quả còn dùng được theo id. Clip mới hoặc đã sửa thì không có trong map.
  Future<Map<String, VideoRecord>> findVideos(List<VideoInfo> videos);

  /// Lưu dung lượng và hash đang có trong [videos].
  Future<void> saveVideos(List<VideoInfo> videos);

  /// Xóa kết quả của những clip không nằm trong [libraryIds].
  Future<void> removeMissingVideos(Set<String> libraryIds);
}

class SqliteAnalysisCache implements AnalysisCache, VideoCache {
  SqliteAnalysisCache({
    this.factory,
    this.path = 'photo_analysis.db',
    this.version = analysisVersion,
  });

  static const _table = 'photo_analysis';
  static const _videoTable = 'video_analysis';

  /// SQLite giới hạn số tham số trong một câu lệnh, nên đọc theo từng phần.
  static const _chunkSize = 500;

  /// Để `null` thì dùng SQLite của điện thoại; test truyền bản chạy trên PC.
  final DatabaseFactory? factory;
  final String path;
  final int version;

  Future<Database>? _database;

  Future<Database> _open() async {
    try {
      return await (_database ??= (factory ?? databaseFactory).openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 3,
          onCreate: (db, _) async {
            await _createTable(db);
            await _createVideoTable(db);
          },
          onUpgrade: (db, oldVersion, _) async {
            // Bảng của bản 1 thiếu cột và kết quả trong đó thuộc phiên bản thuật
            // toán cũ, đằng nào cũng phải tính lại. Từ bản 2 thì giữ nguyên.
            if (oldVersion < 2) {
              await db.execute('DROP TABLE IF EXISTS $_table');
              await _createTable(db);
            }
            await _createVideoTable(db);
          },
        ),
      ));
    } catch (_) {
      _database = null; // lần sau thử mở lại
      rethrow;
    }
  }

  static Future<void> _createTable(Database db) => db.execute('''
    CREATE TABLE $_table (
      id TEXT PRIMARY KEY,
      modified_at INTEGER NOT NULL,
      version INTEGER NOT NULL,
      hash INTEGER NOT NULL,
      sharpness REAL NOT NULL,
      brightness REAL NOT NULL,
      region_sharpness REAL,
      contrast REAL NOT NULL,
      highlight REAL NOT NULL,
      file_size INTEGER NOT NULL
    )
  ''');

  static Future<void> _createVideoTable(Database db) => db.execute('''
    CREATE TABLE $_videoTable (
      id TEXT PRIMARY KEY,
      modified_at INTEGER NOT NULL,
      file_size INTEGER NOT NULL,
      hash TEXT
    )
  ''');

  @override
  Future<Map<String, PhotoRecord>> find(List<PhotoInfo> photos) async {
    final db = await _open();
    final found = <String, PhotoRecord>{};
    for (var start = 0; start < photos.length; start += _chunkSize) {
      final modifiedAt = {
        for (final photo in photos.skip(start).take(_chunkSize))
          photo.id: photo.modifiedAt,
      };
      final rows = await db.query(
        _table,
        where:
            'version = ? AND id IN '
            '(${List.filled(modifiedAt.length, '?').join(',')})',
        whereArgs: [version, ...modifiedAt.keys],
      );
      for (final row in rows) {
        final id = row['id'] as String;
        if (row['modified_at'] != modifiedAt[id]) continue;
        found[id] = (
          analysis: PhotoAnalysis(
            hash: row['hash'] as int,
            sharpness: (row['sharpness'] as num).toDouble(),
            brightness: (row['brightness'] as num).toDouble(),
            regionSharpness: (row['region_sharpness'] as num?)?.toDouble(),
            contrast: (row['contrast'] as num).toDouble(),
            highlight: (row['highlight'] as num).toDouble(),
          ),
          fileSize: row['file_size'] as int,
        );
      }
    }
    return found;
  }

  @override
  Future<void> save(Map<PhotoInfo, PhotoRecord> records) async {
    if (records.isEmpty) return;
    final batch = (await _open()).batch();
    records.forEach((photo, record) {
      batch.insert(_table, {
        'id': photo.id,
        'modified_at': photo.modifiedAt,
        'version': version,
        'hash': record.analysis.hash,
        'sharpness': record.analysis.sharpness,
        'brightness': record.analysis.brightness,
        'region_sharpness': record.analysis.regionSharpness,
        'contrast': record.analysis.contrast,
        'highlight': record.analysis.highlight,
        'file_size': record.fileSize,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    });
    await batch.commit(noResult: true);
  }

  @override
  Future<void> removeMissing(Set<String> libraryIds) =>
      _removeMissing(_table, libraryIds);

  @override
  Future<Map<String, VideoRecord>> findVideos(List<VideoInfo> videos) async {
    final db = await _open();
    final found = <String, VideoRecord>{};
    for (var start = 0; start < videos.length; start += _chunkSize) {
      final modifiedAt = {
        for (final video in videos.skip(start).take(_chunkSize))
          video.id: video.modifiedAt,
      };
      final rows = await db.query(
        _videoTable,
        where: 'id IN (${List.filled(modifiedAt.length, '?').join(',')})',
        whereArgs: [...modifiedAt.keys],
      );
      for (final row in rows) {
        final id = row['id'] as String;
        if (row['modified_at'] != modifiedAt[id]) continue;
        found[id] = (
          fileSize: row['file_size'] as int,
          hash: row['hash'] as String?,
        );
      }
    }
    return found;
  }

  @override
  Future<void> saveVideos(List<VideoInfo> videos) async {
    if (videos.isEmpty) return;
    final batch = (await _open()).batch();
    for (final video in videos) {
      batch.insert(_videoTable, {
        'id': video.id,
        'modified_at': video.modifiedAt,
        'file_size': video.fileSize,
        'hash': video.hash,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }
    await batch.commit(noResult: true);
  }

  @override
  Future<void> removeMissingVideos(Set<String> libraryIds) =>
      _removeMissing(_videoTable, libraryIds);

  Future<void> _removeMissing(String table, Set<String> libraryIds) async {
    final db = await _open();
    var lastId = '';
    while (true) {
      final rows = await db.query(
        table,
        columns: ['id'],
        where: 'id > ?',
        whereArgs: [lastId],
        orderBy: 'id',
        limit: _chunkSize,
      );
      if (rows.isEmpty) return;
      final ids = [for (final row in rows) row['id'] as String];
      lastId = ids.last;

      final missing = ids.where((id) => !libraryIds.contains(id)).toList();
      if (missing.isEmpty) continue;
      await db.delete(
        table,
        where: 'id IN (${List.filled(missing.length, '?').join(',')})',
        whereArgs: missing,
      );
    }
  }

  Future<void> close() async {
    final database = _database;
    _database = null;
    await (await database)?.close();
  }
}
