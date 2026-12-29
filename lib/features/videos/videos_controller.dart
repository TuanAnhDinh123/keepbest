import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:keepbest/core/videos/video_info.dart';
import 'package:keepbest/core/videos/video_suggestions.dart';
import 'package:keepbest/data/analysis_cache.dart';
import 'package:keepbest/data/photo_library.dart';
import 'package:keepbest/data/resolved_store.dart';
import 'package:keepbest/data/video_library.dart';
import 'package:keepbest/features/duplicates/duplicates_controller.dart'
    show DeleteResult;

enum VideosPhase { loading, denied, failed, ready }

typedef VideoDeleteOutcome = ({
  DeleteResult result,
  List<VideoInfo> deleted,
  int failedCount,
});

/// Điều khiển danh sách clip: đọc, tìm clip trùng, chọn, giữ và xóa.
///
/// Danh sách theo dung lượng hiện ra trước, việc so clip trùng chạy tiếp ở sau
/// vì phải đọc hết nội dung file.
class VideosController extends ChangeNotifier {
  VideosController(this.library, this.cache, this.keptStore);

  static const _pageSize = 500;
  static const _sizeBatch = 20;
  static const _sizeTimeout = Duration(seconds: 30);

  final VideoLibrary library;
  final VideoCache cache;
  final KeptVideoStore keptStore;

  VideosPhase _phase = VideosPhase.loading;
  bool _loading = false;
  bool _limitedAccess = false;
  bool _working = false;
  bool _disposed = false;
  bool _keptLoadFailed = false;
  int _checkedCount = 0;
  int _checkTotal = 0;

  /// Khác `null` khi đang so clip trùng, hoàn thành để ngừng giữa chừng.
  Completer<void>? _checkCancel;

  List<VideoInfo> _videos = const [];
  Set<String> _keptIds = const {};
  Set<String> _uncheckedIds = const {};
  List<DuplicateVideos> _duplicates = const [];
  List<VideoInfo> _short = const [];

  /// Id các clip đang chọn. Luôn bắt đầu rỗng, app không bao giờ tự thêm vào.
  final Set<String> _selectedIds = {};

  VideosPhase get phase => _phase;
  bool get limitedAccess => _limitedAccess;
  bool get keptLoadFailed => _keptLoadFailed;

  /// Đang so nội dung các clip có thể trùng nhau.
  bool get checking => _checkCancel != null;
  int get checkedCount => _checkedCount;
  int get checkTotal => _checkTotal;

  /// Chưa được xóa hay giữ. Khi đang so clip trùng thì cũng khóa, vì lúc đó app
  /// chưa biết để cảnh báo người dùng đang xóa hết mọi bản.
  bool get busy => _working || _loading || checking;

  /// Mọi clip, nặng nhất trước.
  List<VideoInfo> get videos => _videos;
  List<DuplicateVideos> get duplicates => _duplicates;
  List<VideoInfo> get shortVideos => _short;
  List<VideoInfo> get keptVideos =>
      _videos.where((video) => isKept(video)).toList();
  List<VideoInfo> get selectedVideos => _videos.where(isSelected).toList();
  int get uncheckedCount => _uncheckedIds.length;

  bool isSelected(VideoInfo video) => _selectedIds.contains(video.id);
  bool isKept(VideoInfo video) => _keptIds.contains(video.id);

  /// Chưa biết clip có trùng hay không: chỉ có trên đám mây, không đọc được,
  /// hoặc người dùng đã bấm dừng.
  bool isUnchecked(VideoInfo video) => _uncheckedIds.contains(video.id);

  /// Các bộ clip trùng đang bị chọn xóa hết mọi bản.
  List<List<VideoInfo>> get fullySelected =>
      fullySelectedCopies(_videos, _selectedIds);

  /// Đọc danh sách clip rồi so clip trùng.
  Future<void> load() async {
    if (busy) return;
    _loading = true;
    _phase = VideosPhase.loading;
    _selectedIds.clear();
    _notify();
    try {
      final access = await library.requestAccess();
      _limitedAccess = access == PhotoAccess.limited;
      if (access == PhotoAccess.denied) {
        _phase = VideosPhase.denied;
        return;
      }
      await _loadKept();
      final (listed, isComplete) = await _listVideos();
      // Danh sách rỗng có thể do bộ nhớ tạm thời không đọc được.
      if (access == PhotoAccess.full && isComplete && listed.isNotEmpty) {
        await _tryCache(
          () => cache.removeMissingVideos({for (final v in listed) v.id}),
        );
      }
      _setVideos(await _withRecords(listed));
      _phase = VideosPhase.ready;
    } catch (error, stack) {
      debugPrint('Không đọc được danh sách clip: $error\n$stack');
      _phase = VideosPhase.failed;
    } finally {
      _loading = false;
      _notify();
    }
    if (_phase == VideosPhase.ready) await checkDuplicates();
  }

  /// So nội dung các clip cùng dung lượng và thời lượng mà chưa có hash.
  Future<void> checkDuplicates() async {
    if (busy || _disposed) return;
    final pending = duplicateCandidates(_videos)
        .where((video) => video.hash == null)
        .toList();
    if (pending.isEmpty) return;

    final cancel = _checkCancel = Completer<void>();
    _checkedCount = 0;
    _checkTotal = pending.length;
    _notify();
    final hashed = <String, VideoInfo>{};
    for (final video in pending) {
      if (cancel.isCompleted) break;
      try {
        final hash = await library.hashVideo(
          video.id,
          cancelled: cancel.future,
        );
        if (hash != null) {
          final result = hashed[video.id] = video.copyWith(hash: hash);
          await _save([result]);
        }
      } catch (error) {
        debugPrint('Không đọc được clip ${video.id}: $error');
      }
      _checkedCount++;
      _notify();
    }
    _checkCancel = null;
    _setVideos([for (final video in _videos) hashed[video.id] ?? video]);
    _notify();
  }

  /// Ngừng so clip trùng. Phần đã so xong vẫn được dùng và đã lưu.
  void stopChecking() {
    final cancel = _checkCancel;
    if (cancel != null && !cancel.isCompleted) cancel.complete();
  }

  void toggle(VideoInfo video) {
    if (_working) return;
    if (!_selectedIds.remove(video.id)) _selectedIds.add(video.id);
    _notify();
  }

  /// Giữ các clip đang chọn, lần sau không gợi ý nữa. Trả về `false` nếu không
  /// lưu được, khi đó lựa chọn vẫn giữ nguyên.
  Future<bool> keepSelected() async {
    final ids = {for (final video in selectedVideos) video.id};
    if (ids.isEmpty) return false;
    return _changeKept(() async {
      await keptStore.keepVideos(ids);
      _keptIds = {..._keptIds, ...ids};
      _selectedIds.removeAll(ids);
    });
  }

  /// Bỏ quyết định giữ một clip. Trả về `false` nếu lỗi.
  Future<bool> forgetKept(VideoInfo video) => _changeKept(() async {
    await keptStore.removeKeptVideos({video.id});
    _keptIds = _keptIds.difference({video.id});
  });

  Future<bool> _changeKept(Future<void> Function() change) async {
    if (busy) return false;
    _working = true;
    _notify();
    try {
      await change();
      _refresh();
      return true;
    } catch (error, stack) {
      debugPrint('Không lưu được quyết định giữ clip: $error\n$stack');
      return false;
    } finally {
      _working = false;
      _notify();
    }
  }

  /// Chuyển các clip đang chọn vào thùng rác, hệ thống sẽ hỏi xác nhận một lần.
  Future<VideoDeleteOutcome> deleteSelected() => _delete(selectedVideos);

  /// Như [deleteSelected], cho các clip đã có bản kiểm tra khớp trên PC.
  Future<VideoDeleteOutcome> deleteCopied(Set<String> ids) =>
      _delete(_videos.where((video) => ids.contains(video.id)).toList());

  Future<VideoDeleteOutcome> _delete(List<VideoInfo> selected) async {
    VideoDeleteOutcome nothing(DeleteResult result) =>
        (result: result, deleted: const [], failedCount: 0);

    if (selected.isEmpty || busy) return nothing(DeleteResult.cancelled);
    _working = true;
    _notify();
    try {
      if (!await library.supportsTrash()) {
        return nothing(DeleteResult.unsupported);
      }
      final moved = await library.moveToTrash([for (final v in selected) v.id]);
      if (moved.isEmpty) return nothing(DeleteResult.cancelled);

      final deleted = selected.where((v) => moved.contains(v.id)).toList();
      _setVideos(_videos.where((v) => !moved.contains(v.id)).toList());
      final failedCount = selected.length - deleted.length;
      return (
        result: failedCount == 0 ? DeleteResult.done : DeleteResult.partial,
        deleted: deleted,
        failedCount: failedCount,
      );
    } catch (error, stack) {
      debugPrint('Chuyển clip vào thùng rác thất bại: $error\n$stack');
      return nothing(DeleteResult.failed);
    } finally {
      _working = false;
      _notify();
    }
  }

  Future<void> _loadKept() async {
    try {
      _keptIds = await keptStore.loadKeptVideos();
      _keptLoadFailed = false;
    } catch (error, stack) {
      debugPrint('Không đọc được clip đã giữ: $error\n$stack');
      _keptLoadFailed = true;
    }
  }

  /// Giá trị thứ hai cho biết chắc chắn đã lấy đủ danh sách hay chưa.
  Future<(List<VideoInfo>, bool)> _listVideos() async {
    final total = await library.countVideos();
    final videos = <String, VideoInfo>{};
    for (var start = 0; start < total && !_disposed; start += _pageSize) {
      final page = await library.loadVideos(
        start: start,
        count: math.min(_pageSize, total - start),
      );
      for (final video in page) {
        videos.putIfAbsent(video.id, () => video);
      }
    }
    final isComplete =
        videos.length == total && await library.countVideos() == total;
    return (videos.values.toList(), isComplete);
  }

  /// Điền dung lượng và hash từ cache, clip chưa có thì đọc dung lượng.
  Future<List<VideoInfo>> _withRecords(List<VideoInfo> listed) async {
    final records =
        await _tryCache(() => cache.findVideos(_cacheable(listed))) ?? const {};
    final result = [
      for (final video in listed)
        if (records[video.id] case final record?)
          video.copyWith(fileSize: record.fileSize, hash: record.hash),
    ];
    final pending = [
      for (final video in listed)
        if (!records.containsKey(video.id)) video,
    ];
    for (var i = 0; i < pending.length && !_disposed; i += _sizeBatch) {
      final batch = await Future.wait(
        pending.skip(i).take(_sizeBatch).map(_withSize),
      );
      await _save(batch);
      result.addAll(batch);
    }
    return result;
  }

  Future<VideoInfo> _withSize(VideoInfo video) async {
    if (!video.isLocal) return video;
    try {
      final size = await library.fileSize(video.id).timeout(_sizeTimeout);
      return video.copyWith(fileSize: size);
    } catch (error) {
      debugPrint('Không đọc được dung lượng clip ${video.id}: $error');
      return video;
    }
  }

  void _setVideos(List<VideoInfo> videos) {
    _videos = sortBySize(videos);
    _uncheckedIds = {
      for (final video in _videos)
        if (video.hash == null && (!video.isLocal || video.fileSize <= 0))
          video.id,
      for (final video in duplicateCandidates(_videos))
        if (video.hash == null) video.id,
    };
    _selectedIds.retainAll({for (final video in _videos) video.id});
    _refresh();
  }

  void _refresh() {
    _duplicates = suggestDuplicates(_videos, keptIds: _keptIds);
    _short = suggestShort(_videos, keptIds: _keptIds);
  }

  /// Chưa biết dung lượng thì không lưu, để lần sau đọc lại.
  Future<void> _save(List<VideoInfo> videos) => _tryCache(
    () => cache.saveVideos([
      for (final video in _cacheable(videos))
        if (video.fileSize > 0) video,
    ]),
  );

  /// Không rõ thời gian sửa thì không biết clip có bị đổi hay không.
  static List<VideoInfo> _cacheable(List<VideoInfo> videos) =>
      videos.where((video) => video.modifiedAt > 0).toList();

  /// Cache lỗi thì chỉ chậm hơn chứ không hỏng.
  Future<T?> _tryCache<T>(Future<T> Function() action) async {
    try {
      return await action();
    } catch (error) {
      debugPrint('Lỗi cache clip: $error');
      return null;
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    stopChecking();
    super.dispose();
  }
}
