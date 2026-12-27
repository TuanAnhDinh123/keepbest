import 'dart:isolate';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:keepbest/core/analysis/photo_analysis.dart';
import 'package:keepbest/core/hashing/dhash.dart';
import 'package:keepbest/core/photo_info.dart';
import 'package:keepbest/data/analysis_cache.dart';
import 'package:keepbest/data/photo_library.dart';

/// Quét toàn bộ thư viện: ảnh đã có kết quả trong cache thì dùng lại, chỉ phân
/// tích ảnh mới hoặc đã sửa.
class LibraryScanner {
  LibraryScanner(this.library, this.cache);

  /// Số ảnh mỗi lần đọc danh sách và tra cache.
  static const pageSize = 500;

  /// Số ảnh phân tích rồi lưu cache trong một đợt.
  static const batchSize = 20;

  /// Quá thời gian này thì coi như ảnh lỗi, để một ảnh không làm treo lần quét.
  static const _photoTimeout = Duration(seconds: 30);

  final PhotoLibrary library;
  final AnalysisCache cache;

  /// Trả về các ảnh đã xử lý, theo thứ tự của thư viện. Ảnh lỗi có hash `null`.
  ///
  /// [shouldStop] được hỏi giữa các đợt; dừng thì trả về phần đã làm xong, phần
  /// đó cũng đã nằm trong cache nên lần sau quét tiếp từ đấy.
  /// [fullAccess] là app có quyền xem toàn bộ ảnh hay không.
  Future<List<PhotoInfo>> scan({
    required bool fullAccess,
    required bool Function() shouldStop,
    required void Function(int done, int total) onProgress,
  }) async {
    final (photos, isComplete) = await _listPhotos(shouldStop);
    if (shouldStop()) return const [];
    onProgress(0, photos.length);

    // Danh sách rỗng có thể do bộ nhớ tạm thời không đọc được, đừng xóa cache.
    if (fullAccess && isComplete && photos.isNotEmpty) {
      await _tryCache(
        () => cache.removeMissing({for (final photo in photos) photo.id}),
      );
    }

    final results = <PhotoInfo>[];
    for (var start = 0; start < photos.length; start += pageSize) {
      if (shouldStop()) break;
      final page = photos.sublist(
        start,
        math.min(start + pageSize, photos.length),
      );
      final records = {...?await _tryCache(() => cache.find(_cacheable(page)))};
      final pending = [
        for (final photo in page)
          if (!records.containsKey(photo.id)) photo,
      ];

      var done = results.length + page.length - pending.length;
      onProgress(done, photos.length);
      final processed = {...records.keys};
      for (var i = 0; i < pending.length && !shouldStop(); i += batchSize) {
        final batch = pending.skip(i).take(batchSize).toList();
        records.addAll(await _analyzeAndSave(batch));
        processed.addAll(batch.map((photo) => photo.id));
        done += batch.length;
        onProgress(done, photos.length);
      }

      for (final photo in page) {
        if (!processed.contains(photo.id)) continue;
        final record = records[photo.id];
        results.add(
          photo.withScanResult(
            hash: record?.analysis.hash,
            fileSize: record?.fileSize ?? 0,
          ),
        );
      }
    }
    return results;
  }

  /// Đọc thông tin ảnh theo từng trang (chỉ thông tin, không có dữ liệu ảnh).
  /// Giá trị thứ hai cho biết chắc chắn đã lấy đủ danh sách hay chưa.
  Future<(List<PhotoInfo>, bool)> _listPhotos(
    bool Function() shouldStop,
  ) async {
    final total = await library.countPhotos();
    // Thư viện có thể thay đổi giữa hai lần lấy trang, bỏ ảnh bị lặp.
    final photos = <String, PhotoInfo>{};
    for (var start = 0; start < total; start += pageSize) {
      if (shouldStop()) return (const <PhotoInfo>[], false);
      final page = await library.loadPhotos(
        start: start,
        count: math.min(pageSize, total - start),
      );
      for (final photo in page) {
        photos.putIfAbsent(photo.id, () => photo);
      }
    }
    final isComplete =
        photos.length == total && await library.countPhotos() == total;
    return (photos.values.toList(), isComplete);
  }

  Future<Map<String, PhotoRecord>> _analyzeAndSave(
    List<PhotoInfo> batch,
  ) async {
    final loaded = await Future.wait(batch.map(_loadPhotoData));
    final analyses = await _analyzeInIsolate([
      for (final (pixels, _) in loaded) pixels,
    ]);
    final records = <PhotoInfo, PhotoRecord>{
      for (final (i, photo) in batch.indexed)
        if (analyses[i] case final analysis?)
          photo: (analysis: analysis, fileSize: loaded[i].$2),
    };
    // Chưa biết dung lượng thì không lưu, để lần sau đọc lại.
    await _tryCache(
      () => cache.save({
        for (final photo in _cacheable(records.keys))
          if (records[photo]!.fileSize > 0) photo: records[photo]!,
      }),
    );
    return {
      for (final MapEntry(key: photo, value: record) in records.entries)
        photo.id: record,
    };
  }

  /// Không rõ thời gian sửa thì không biết ảnh có bị đổi hay không, nên không
  /// dùng cache cho ảnh đó.
  static List<PhotoInfo> _cacheable(Iterable<PhotoInfo> photos) =>
      photos.where((photo) => photo.modifiedAt > 0).toList();

  /// Một ảnh hỏng không được làm dừng cả lần quét.
  Future<(RgbaImage?, int)> _loadPhotoData(PhotoInfo photo) async {
    try {
      final pixels = await library
          .loadSmallPixels(photo.id)
          .timeout(_photoTimeout);
      final size = await library.fileSize(photo.id).timeout(_photoTimeout);
      return (pixels, size);
    } catch (error) {
      debugPrint('Không đọc được ảnh ${photo.id}: $error');
      return (null, 0);
    }
  }

  /// Cache lỗi (ví dụ hết bộ nhớ) thì chỉ quét chậm hơn chứ không hỏng.
  Future<T?> _tryCache<T>(Future<T> Function() action) async {
    try {
      return await action();
    } catch (error) {
      debugPrint('Lỗi cache phân tích ảnh: $error');
      return null;
    }
  }
}

// Để ngoài class để isolate chỉ nhận danh sách ảnh, không kéo theo scanner.
Future<List<PhotoAnalysis?>> _analyzeInIsolate(List<RgbaImage?> images) =>
    Isolate.run(() => analyzePhotos(images));
