import 'dart:isolate';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:keepbest/core/grouping/duplicate_selection.dart';
import 'package:keepbest/core/grouping/group_photos.dart';
import 'package:keepbest/core/hashing/dhash.dart';
import 'package:keepbest/core/photo_info.dart';
import 'package:keepbest/data/photo_library.dart';

enum ScanPhase { idle, denied, scanning, done, failed }

/// Phạm vi quét: toàn bộ thư viện hoặc [DuplicatesController.recentScanLimit]
/// ảnh gần nhất.
enum ScanScope { all, recent }

enum DeleteResult { done, partial, cancelled, unsupported, failed }

/// Kết quả một lần xóa: [deleted] là các ảnh đã thực sự vào thùng rác,
/// [failedCount] là số ảnh được yêu cầu xóa nhưng không xóa được.
class DeleteOutcome {
  const DeleteOutcome(
    this.result, {
    this.deleted = const [],
    this.failedCount = 0,
  });

  final DeleteResult result;
  final List<PhotoInfo> deleted;
  final int failedCount;

  int get deletedBytes =>
      deleted.fold(0, (total, photo) => total + photo.fileSize);
}

/// Điều khiển việc quét, gom nhóm, chọn và xóa ảnh trùng.
class DuplicatesController extends ChangeNotifier {
  DuplicatesController(this.library);

  /// Số ảnh mới nhất được quét khi chọn "ảnh gần nhất".
  static const recentScanLimit = 1200;
  static const _batchSize = 20;

  final PhotoLibrary library;

  ScanScope _scope = ScanScope.recent;
  ScanPhase _phase = ScanPhase.idle;
  bool _limitedAccess = false;
  bool _deleting = false;
  bool _disposed = false;
  int _scannedCount = 0;
  int _totalCount = 0;
  int _threshold = defaultHammingThreshold;
  List<PhotoInfo> _photos = const [];
  DuplicateSelection _selection = DuplicateSelection();

  /// Phạm vi của lần quét gần nhất.
  ScanScope get scope => _scope;
  ScanPhase get phase => _phase;
  bool get limitedAccess => _limitedAccess;
  bool get deleting => _deleting;
  int get scannedCount => _scannedCount;
  int get totalCount => _totalCount;
  int get threshold => _threshold;

  /// Số ảnh không đọc được nên không so sánh.
  int get unreadableCount => _photos.where((p) => p.hash == null).length;

  List<DuplicateGroup> get groups => _selection.groups;
  List<PhotoInfo> get selectedPhotos => _selection.selectedPhotos;

  bool isSelected(DuplicateGroup group, PhotoInfo photo) =>
      _selection.isSelected(group, photo);

  List<PhotoInfo> selectedIn(DuplicateGroup group) =>
      _selection.selectedIn(group);

  /// Nhóm hiện tại chứa ảnh này. Đổi tấm giữ sẽ tạo nhóm mới nên màn hình xem
  /// ảnh dùng hàm này để luôn lấy nhóm mới nhất.
  DuplicateGroup? groupOf(String photoId) {
    for (final group in groups) {
      if (group.photos.any((p) => p.id == photoId)) return group;
    }
    return null;
  }

  Future<void> scan(ScanScope scope) async {
    if (_phase == ScanPhase.scanning || _deleting) return;
    _scope = scope;
    _phase = ScanPhase.scanning;
    _scannedCount = 0;
    _totalCount = 0;
    _photos = const [];
    _selection = DuplicateSelection();
    _notify();

    try {
      final access = await library.requestAccess();
      _limitedAccess = access == PhotoAccess.limited;
      if (access == PhotoAccess.denied) {
        _phase = ScanPhase.denied;
        _notify();
        return;
      }

      final recent = await library.loadPhotos(
        limit: scope == ScanScope.recent ? recentScanLimit : null,
      );
      _totalCount = recent.length;
      _notify();

      final scanned = <PhotoInfo>[];
      for (var start = 0; start < recent.length; start += _batchSize) {
        if (_disposed) return;
        final end = math.min(start + _batchSize, recent.length);
        scanned.addAll(await _scanBatch(recent.sublist(start, end)));
        _scannedCount = scanned.length;
        _notify();
      }

      _photos = scanned;
      _regroup();
      _phase = ScanPhase.done;
    } catch (error, stack) {
      debugPrint('Quét ảnh thất bại: $error\n$stack');
      _phase = ScanPhase.failed;
    }
    _notify();
  }

  void setThreshold(int value) {
    if (value == _threshold || _deleting) return;
    _threshold = value;
    _regroup();
    _notify();
  }

  void toggle(DuplicateGroup group, PhotoInfo photo) {
    if (_deleting) return;
    _selection.toggle(group, photo);
    _notify();
  }

  void setKeeper(DuplicateGroup group, PhotoInfo photo) {
    if (_deleting) return;
    _selection.setKeeper(group, photo);
    _notify();
  }

  /// Chuyển mọi ảnh đang chọn vào thùng rác, hệ thống sẽ hỏi xác nhận một lần.
  Future<DeleteOutcome> deleteSelected() => _delete(selectedPhotos);

  /// Chỉ xóa các ảnh đang chọn trong [group], qua một lần xác nhận của hệ thống.
  Future<DeleteOutcome> deleteGroup(DuplicateGroup group) =>
      _delete(selectedIn(group));

  /// Không quét hay gom nhóm lại: chỉ bỏ những ảnh đã thực sự bị xóa, để vị trí
  /// cuộn và lựa chọn ở các nhóm khác giữ nguyên.
  Future<DeleteOutcome> _delete(List<PhotoInfo> photos) async {
    if (photos.isEmpty || _deleting) {
      return const DeleteOutcome(DeleteResult.cancelled);
    }
    _deleting = true;
    _notify();
    try {
      if (!await library.supportsTrash()) {
        return const DeleteOutcome(DeleteResult.unsupported);
      }
      final moved = await library.moveToTrash([for (final p in photos) p.id]);
      if (moved.isEmpty) return const DeleteOutcome(DeleteResult.cancelled);

      final deleted = [
        for (final p in photos)
          if (moved.contains(p.id)) p,
      ];
      final deletedIds = {for (final p in deleted) p.id};
      _photos = _photos.where((p) => !deletedIds.contains(p.id)).toList();
      _totalCount -= deleted.length;
      _selection.removeDeleted(deletedIds);
      final failedCount = photos.length - deleted.length;
      return DeleteOutcome(
        failedCount == 0 ? DeleteResult.done : DeleteResult.partial,
        deleted: deleted,
        failedCount: failedCount,
      );
    } catch (error, stack) {
      debugPrint('Chuyển ảnh vào thùng rác thất bại: $error\n$stack');
      return const DeleteOutcome(DeleteResult.failed);
    } finally {
      _deleting = false;
      _notify();
    }
  }

  Future<List<PhotoInfo>> _scanBatch(List<PhotoInfo> batch) async {
    final loaded = await Future.wait(batch.map(_loadPhotoData));
    final hashes = await _hashInIsolate([
      for (final (pixels, _) in loaded) pixels,
    ]);
    return [
      for (var i = 0; i < batch.length; i++)
        batch[i].withScanResult(hash: hashes[i], fileSize: loaded[i].$2),
    ];
  }

  /// Một ảnh hỏng không được làm dừng cả lần quét.
  Future<(RgbaImage?, int)> _loadPhotoData(PhotoInfo photo) async {
    try {
      final pixels = await library.loadSmallPixels(photo.id);
      return (pixels, await library.fileSize(photo.id));
    } catch (error) {
      debugPrint('Không đọc được ảnh ${photo.id}: $error');
      return (null, 0);
    }
  }

  void _regroup() {
    _selection.setGroups(groupSimilarPhotos(_photos, threshold: _threshold));
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

// Để ngoài class để isolate chỉ nhận danh sách ảnh, không kéo theo controller.
Future<List<int?>> _hashInIsolate(List<RgbaImage?> images) =>
    Isolate.run(() => computeDHashes(images));
