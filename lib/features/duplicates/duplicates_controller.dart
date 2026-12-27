import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:keepbest/core/grouping/duplicate_selection.dart';
import 'package:keepbest/core/grouping/group_photos.dart';
import 'package:keepbest/core/grouping/resolved_group.dart';
import 'package:keepbest/core/junk/junk_photos.dart';
import 'package:keepbest/core/photo_info.dart';
import 'package:keepbest/data/analysis_cache.dart';
import 'package:keepbest/data/library_scanner.dart';
import 'package:keepbest/data/photo_library.dart';
import 'package:keepbest/data/resolved_store.dart';

enum ScanPhase { idle, denied, scanning, done, failed }

enum DeleteResult { done, partial, cancelled, unsupported, failed }

/// Kết quả một lần xóa: [deleted] là các ảnh đã thực sự vào thùng rác,
/// [failedCount] là số ảnh được yêu cầu xóa nhưng không xóa được.
class DeleteOutcome {
  const DeleteOutcome(
    this.result, {
    this.deleted = const [],
    this.failedCount = 0,
    this.resolvedSaved = true,
  });

  final DeleteResult result;
  final List<PhotoInfo> deleted;
  final int failedCount;

  /// `false` nếu ảnh đã xóa nhưng không lưu được nhóm vào mục đã xử lý.
  final bool resolvedSaved;

  int get deletedBytes => totalBytes(deleted);
}

/// Điều khiển việc quét, gom nhóm, chọn và xóa ảnh trùng cùng ảnh linh tinh.
class DuplicatesController extends ChangeNotifier {
  DuplicatesController(this.library, AnalysisCache cache, this.resolvedStore)
    : _scanner = LibraryScanner(library, cache);

  final PhotoLibrary library;
  final ResolvedStore resolvedStore;
  final LibraryScanner _scanner;

  ScanPhase _phase = ScanPhase.idle;
  bool _limitedAccess = false;
  bool _working = false;
  bool _stopRequested = false;
  bool _regrouping = false;
  int _regroupRun = 0;
  bool _disposed = false;
  int _scannedCount = 0;
  int _totalCount = 0;
  int _threshold = defaultHammingThreshold;
  List<PhotoInfo> _photos = const [];
  DuplicateSelection _selection = DuplicateSelection();
  List<ResolvedGroup> _resolved = const [];
  bool _resolvedLoadFailed = false;
  Set<String> _keptSingles = const {};
  Map<JunkCategory, List<PhotoInfo>> _junk = findJunk(const []);

  /// Id các ảnh linh tinh đang được chọn. Luôn bắt đầu rỗng, app không bao giờ
  /// tự thêm vào đây.
  final Set<String> _junkSelected = {};

  ScanPhase get phase => _phase;
  bool get limitedAccess => _limitedAccess;

  /// Đang xóa ảnh hoặc đang lưu quyết định, tạm khóa mọi lựa chọn.
  bool get working => _working;

  /// Đang làm việc trên hoặc đang gom nhóm lại, chưa được xóa tiếp.
  bool get busy => _working || _regrouping;

  /// Người dùng đã bấm dừng ở lần quét này.
  bool get stopRequested => _stopRequested;

  /// Số ảnh đã xử lý. Ít hơn [totalCount] nếu dừng giữa chừng.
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

  bool isAllSelected(DuplicateGroup group) => _selection.isAllSelected(group);

  bool wasKept(PhotoInfo photo) => _selection.wasKept(photo);

  bool isNew(DuplicateGroup group, PhotoInfo photo) =>
      _selection.isNew(group, photo);

  /// Các nhóm đã xử lý, mới nhất trước.
  List<ResolvedGroup> get resolvedGroups => _resolved;

  /// Không đọc được danh sách đã xử lý, nên nhóm cũ có thể hiện lại.
  bool get resolvedLoadFailed => _resolvedLoadFailed;

  /// Các ảnh lẻ đã chọn giữ, mới nhất trước.
  Set<String> get keptSingles => _keptSingles;

  /// Các ảnh linh tinh trong một mục, mới nhất trước.
  List<PhotoInfo> junkIn(JunkCategory category) => _junk[category]!;

  bool isJunkSelected(PhotoInfo photo) => _junkSelected.contains(photo.id);

  List<PhotoInfo> junkSelectedIn(JunkCategory category) =>
      junkIn(category).where(isJunkSelected).toList();

  /// Nhóm hiện tại chứa ảnh này, `null` nếu nhóm đã được xử lý xong.
  DuplicateGroup? groupOf(String photoId) {
    for (final group in groups) {
      if (group.photos.any((p) => p.id == photoId)) return group;
    }
    return null;
  }

  /// Quét toàn bộ thư viện. Ảnh đã phân tích ở lần trước thì dùng lại kết quả.
  Future<void> scan() async {
    if (_phase == ScanPhase.scanning || _working) return;
    _phase = ScanPhase.scanning;
    _stopRequested = false;
    _scannedCount = 0;
    _totalCount = 0;
    _photos = const [];
    _selection = DuplicateSelection();
    _junkSelected.clear();
    _refreshJunk();
    _notify();

    try {
      final access = await library.requestAccess();
      _limitedAccess = access == PhotoAccess.limited;
      if (access == PhotoAccess.denied) {
        _phase = ScanPhase.denied;
        _notify();
        return;
      }

      _photos = await _scanner.scan(
        fullAccess: access == PhotoAccess.full,
        shouldStop: () => _stopRequested || _disposed,
        onProgress: (done, total) {
          _scannedCount = done;
          _totalCount = total;
          _notify();
        },
      );
      if (_disposed) return;
      if (_stopRequested && _photos.isEmpty) {
        _phase = ScanPhase.idle;
      } else {
        await loadResolved();
        await _regroup();
        _phase = ScanPhase.done;
      }
    } catch (error, stack) {
      debugPrint('Quét ảnh thất bại: $error\n$stack');
      _phase = ScanPhase.failed;
    }
    _notify();
  }

  /// Dừng sau đợt ảnh đang làm dở, rồi hiện kết quả của phần đã xử lý.
  void stopScan() {
    if (_phase != ScanPhase.scanning || _stopRequested) return;
    _stopRequested = true;
    _notify();
  }

  Future<void> setThreshold(int value) async {
    if (value == _threshold || _working) return;
    _threshold = value;
    try {
      await _regroup();
    } catch (error, stack) {
      debugPrint('Gom nhóm thất bại: $error\n$stack');
    }
  }

  void toggle(DuplicateGroup group, PhotoInfo photo) {
    if (_working) return;
    _selection.toggle(group, photo);
    _notify();
  }

  /// Chọn xóa mọi ảnh trong nhóm. Chưa xóa gì cho đến khi người dùng bấm xóa.
  void selectAll(DuplicateGroup group) {
    if (_working) return;
    _selection.selectAll(group);
    _notify();
  }

  /// Giữ mọi ảnh trong nhóm và coi như đã xử lý xong. Trả về `false` nếu không
  /// lưu được, khi đó nhóm vẫn ở trong danh sách duyệt.
  Future<bool> keepAll(DuplicateGroup group) async {
    if (busy) return false;
    _working = true;
    _notify();
    try {
      final saved = await _saveResolved([
        GroupResolution(
          keptIds: {for (final photo in group.photos) photo.id},
          deletedIds: group.deletedIds,
        ),
      ]);
      if (saved) {
        _selection.removeGroup(group);
        _refreshJunk();
      }
      return saved;
    } finally {
      _working = false;
      _notify();
    }
  }

  void toggleJunk(PhotoInfo photo) {
    if (_working) return;
    if (!_junkSelected.remove(photo.id)) _junkSelected.add(photo.id);
    _notify();
  }

  /// Chọn hoặc bỏ chọn mọi ảnh trong một mục.
  void setAllJunkSelected(JunkCategory category, {required bool selected}) {
    if (_working) return;
    final ids = [for (final photo in junkIn(category)) photo.id];
    selected ? _junkSelected.addAll(ids) : _junkSelected.removeAll(ids);
    _notify();
  }

  /// Giữ lại các ảnh đang chọn trong một mục, lần quét sau không hiện nữa. Trả
  /// về `false` nếu không lưu được, khi đó lựa chọn vẫn giữ nguyên.
  Future<bool> keepSelectedJunk(JunkCategory category) async {
    final ids = {for (final photo in junkSelectedIn(category)) photo.id};
    if (ids.isEmpty || busy) return false;
    _working = true;
    _notify();
    try {
      await resolvedStore.keepSingles(ids);
      _keptSingles = {...ids, ..._keptSingles};
      _refreshJunk();
      return true;
    } catch (error, stack) {
      debugPrint('Không lưu được ảnh đã giữ: $error\n$stack');
      return false;
    } finally {
      _working = false;
      _notify();
    }
  }

  /// Bỏ quyết định giữ của các ảnh lẻ. Trả về `false` nếu lỗi.
  Future<bool> forgetKeptSingles(Set<String> ids) async {
    if (ids.isEmpty || busy || _phase == ScanPhase.scanning) return false;
    _working = true;
    _notify();
    try {
      await resolvedStore.removeKeptSingles(ids);
      _keptSingles = _keptSingles.difference(ids);
      if (_phase == ScanPhase.done) await _regroup();
      return true;
    } catch (error, stack) {
      debugPrint('Không bỏ được quyết định giữ: $error\n$stack');
      return false;
    } finally {
      _working = false;
      _notify();
    }
  }

  /// Đọc lại danh sách nhóm đã xử lý và ảnh lẻ đã giữ từ máy.
  Future<void> loadResolved() async {
    try {
      _resolved = await resolvedStore.load();
      _keptSingles = await resolvedStore.loadKeptSingles();
      _resolvedLoadFailed = false;
    } catch (error, stack) {
      debugPrint('Không đọc được nhóm đã xử lý: $error\n$stack');
      _resolvedLoadFailed = true;
    }
    _refreshJunk();
    _notify();
  }

  /// Đưa một nhóm đã xử lý lại vào danh sách duyệt. Trả về `false` nếu lỗi.
  Future<bool> restore(ResolvedGroup group) async {
    if (busy || _phase == ScanPhase.scanning) return false;
    _working = true;
    _notify();
    try {
      await resolvedStore.remove(group.id);
      _resolved = [
        for (final other in _resolved)
          if (other.id != group.id) other,
      ];
      if (_phase == ScanPhase.done) await _regroup();
      return true;
    } catch (error, stack) {
      debugPrint('Không đưa lại được nhóm: $error\n$stack');
      return false;
    } finally {
      _working = false;
      _notify();
    }
  }

  Future<bool> _saveResolved(List<GroupResolution> resolutions) async {
    if (resolutions.isEmpty) return true;
    try {
      await resolvedStore.add(resolutions);
    } catch (error, stack) {
      debugPrint('Không lưu được nhóm đã xử lý: $error\n$stack');
      return false;
    }
    await loadResolved();
    return true;
  }

  /// Chuyển mọi ảnh đang chọn vào thùng rác, hệ thống sẽ hỏi xác nhận một lần.
  Future<DeleteOutcome> deleteSelected() => _delete(selectedPhotos);

  /// Chỉ xóa các ảnh đang chọn trong [group], qua một lần xác nhận của hệ thống.
  Future<DeleteOutcome> deleteGroup(DuplicateGroup group) =>
      _delete(selectedIn(group));

  /// Chỉ xóa các ảnh đang chọn trong một mục ảnh linh tinh.
  Future<DeleteOutcome> deleteSelectedJunk(JunkCategory category) =>
      _delete(junkSelectedIn(category));

  /// Không quét hay gom nhóm lại: chỉ bỏ những ảnh đã thực sự bị xóa, để vị trí
  /// cuộn và lựa chọn ở các nhóm khác giữ nguyên.
  Future<DeleteOutcome> _delete(List<PhotoInfo> photos) async {
    if (photos.isEmpty || busy) {
      return const DeleteOutcome(DeleteResult.cancelled);
    }
    _working = true;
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
      _scannedCount -= deleted.length;
      _totalCount -= deleted.length;
      final resolvedSaved = await _saveResolved(
        _selection.removeDeleted(deletedIds),
      );
      _refreshJunk();
      final failedCount = photos.length - deleted.length;
      return DeleteOutcome(
        failedCount == 0 ? DeleteResult.done : DeleteResult.partial,
        deleted: deleted,
        failedCount: failedCount,
        resolvedSaved: resolvedSaved,
      );
    } catch (error, stack) {
      debugPrint('Chuyển ảnh vào thùng rác thất bại: $error\n$stack');
      return const DeleteOutcome(DeleteResult.failed);
    } finally {
      _working = false;
      _notify();
    }
  }

  /// Gom nhóm trong isolate. Nếu bị gọi lại trong lúc đang chạy (kéo thanh
  /// ngưỡng liên tục, quét lại) thì chỉ kết quả của lần gọi cuối được dùng.
  Future<void> _regroup() async {
    final run = ++_regroupRun;
    _regrouping = true;
    _notify();
    try {
      final groups = await _groupInIsolate(_photos, _threshold);
      if (run == _regroupRun) {
        _selection.setGroups(groups, decidedIds: _decidedIds);
        _refreshJunk();
      }
    } finally {
      if (run == _regroupRun) {
        _regrouping = false;
        _notify();
      }
    }
  }

  /// Mọi ảnh người dùng đã quyết định giữ, theo nhóm hoặc từng ảnh.
  Set<String> get _decidedIds => {
    for (final group in _resolved) ...group.keptIds,
    ..._keptSingles,
  };

  /// Chia lại các mục ảnh linh tinh. Phải gọi mỗi khi danh sách ảnh, nhóm trùng
  /// hoặc quyết định giữ thay đổi. Ảnh rời khỏi mục thì cũng bị bỏ chọn.
  void _refreshJunk() {
    _junk = findJunk(
      _photos,
      excludedIds: {
        ..._decidedIds,
        for (final group in groups)
          for (final photo in group.photos) photo.id,
      },
    );
    _junkSelected.retainAll({
      for (final photos in _junk.values)
        for (final photo in photos) photo.id,
    });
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
Future<List<List<PhotoInfo>>> _groupInIsolate(
  List<PhotoInfo> photos,
  int threshold,
) => Isolate.run(() => groupSimilarPhotos(photos, threshold: threshold));
