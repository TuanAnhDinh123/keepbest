import 'dart:io';

import 'package:keepbest/core/videos/video_info.dart';
import 'package:keepbest/data/file_hasher.dart';
import 'package:keepbest/data/photo_library.dart';
import 'package:keepbest/data/temp_copies.dart';
import 'package:flutter/foundation.dart';
import 'package:photo_manager/photo_manager.dart';

/// Cổng truy cập các clip trong thư viện của điện thoại.
abstract interface class VideoLibrary implements ThumbnailSource {
  Future<PhotoAccess> requestAccess();

  /// Mở bảng chọn thêm khi người dùng chỉ cho phép một phần thư viện.
  Future<void> chooseMore();

  Future<void> openSettings();

  /// Số clip app được phép xem.
  Future<int> countVideos();

  /// Lấy một trang clip, chưa có dung lượng và hash. Trang có thể ít hơn [count]
  /// nếu có clip đã mất file.
  Future<List<VideoInfo>> loadVideos({required int start, required int count});

  Future<int> fileSize(String id);

  /// Hash toàn bộ nội dung. Trả về `null` nếu bị ngừng qua [cancelled] hoặc
  /// không đọc được trực tiếp file trên máy.
  Future<String?> hashVideo(String id, {Future<void>? cancelled});

  /// Địa chỉ của clip trên máy để phát xem trước, `null` nếu không có.
  /// Khác `null` thì phải gọi [releasePlayable] khi xem xong.
  Future<Uri?> playableUri(String id);

  /// Dọn bản sao tạm (nếu có) của clip vừa xem.
  void releasePlayable(String id);

  /// Đường dẫn file gốc để chép sang PC, `null` nếu không đọc thẳng được.
  Future<String?> originalPath(String id);

  /// Clip đã xóa có khôi phục được không, giống như với ảnh.
  Future<bool> supportsTrash();

  /// Chuyển clip vào thùng rác sau một lần xác nhận của hệ thống.
  /// Trả về id các clip đã chuyển, rỗng nếu người dùng từ chối.
  Future<Set<String>> moveToTrash(List<String> ids);
}

class DeviceVideoLibrary implements VideoLibrary {
  DeviceVideoLibrary(this._photos);

  static const _maxSubSecondVideos = 10000;

  /// Mặc định photo_manager bỏ clip không rõ thời lượng hoặc kích thước khung
  /// hình, ở đây vẫn lấy.
  static final _allVideos = FilterOptionGroup(
    videoOption: const FilterOption(
      sizeConstraint: SizeConstraint(ignoreSize: true),
      durationConstraint: DurationConstraint(allowNullable: true),
    ),
    orders: const [OrderOption()],
  );

  static final _subSecondVideos = FilterOptionGroup(
    videoOption: const FilterOption(
      sizeConstraint: SizeConstraint(ignoreSize: true),
      durationConstraint: DurationConstraint(
        min: Duration(milliseconds: 1),
        max: Duration(milliseconds: 999),
      ),
    ),
  );

  /// Thumbnail, quyền chung và thùng rác chỉ cần id, giống hệt như với ảnh.
  final DevicePhotoLibrary _photos;

  /// Chỉ dùng trên iOS.
  final _copies = TempCopies((id) => _videoWithId(id).originFile);
  bool _clearedOldCopies = false;

  static AssetEntity _videoWithId(String id) =>
      AssetEntity(id: id, typeInt: AssetType.video.index, width: 0, height: 0);

  @override
  Future<PhotoAccess> requestAccess() async {
    final access = await requestMediaAccess(RequestType.video);
    if (Platform.isIOS && !_clearedOldCopies && access != PhotoAccess.denied) {
      _clearedOldCopies = true;
      try {
        // Bản sao tạm còn sót nếu lần trước app bị tắt giữa chừng.
        await PhotoManager.clearFileCache();
      } catch (error) {
        debugPrint('Không dọn được bản sao tạm: $error');
      }
    }
    return access;
  }

  @override
  Future<void> chooseMore() => _photos.chooseMorePhotos();

  @override
  Future<void> openSettings() => _photos.openSettings();

  @override
  Future<int> countVideos() => PhotoManager.getAssetCount(
    type: RequestType.video,
    filterOption: _allVideos,
  );

  @override
  Future<List<VideoInfo>> loadVideos({
    required int start,
    required int count,
  }) async {
    final page = await PhotoManager.getAssetListRange(
      start: start,
      end: start + count,
      type: RequestType.video,
      filterOption: _allVideos,
    );
    // Thời lượng chỉ có tới giây, nên 0 có thể là "chưa tới một giây" hoặc
    // "không rõ". Hỏi riêng để phân biệt.
    final subSecondIds = page.any((asset) => asset.duration == 0)
        ? {
            for (final asset in await PhotoManager.getAssetListRange(
              start: 0,
              end: _maxSubSecondVideos,
              type: RequestType.video,
              filterOption: _subSecondVideos,
            ))
              asset.id,
          }
        : const <String>{};
    return [
      for (final asset in page)
        VideoInfo(
          id: asset.id,
          takenAt: asset.createDateTime,
          duration: asset.duration > 0
              ? asset.videoDuration
              : subSecondIds.contains(asset.id)
              ? Duration.zero
              : null,
          modifiedAt: asset.modifiedDateSecond ?? 0,
          isFavorite: asset.isFavorite,
          isLocal: await asset.isLocallyAvailable(isOrigin: true),
        ),
    ];
  }

  @override
  Future<int> fileSize(String id) => _videoWithId(id).fileSize;

  @override
  Future<String?> hashVideo(String id, {Future<void>? cancelled}) async {
    // Trên Android 10, photo_manager phải chép cả clip vào bộ nhớ của app mới
    // đọc được. Clip có thể rất nặng nên bỏ qua.
    if (Platform.isAndroid && !await supportsTrash()) return null;
    if (Platform.isIOS) {
      // Không để hệ thống tải clip từ iCloud về.
      if (!await _videoWithId(id).isLocallyAvailable(isOrigin: true)) {
        return null;
      }
      final copy = await _copies.acquire(id);
      if (copy == null) return null;
      try {
        return await hashFile(copy.path, cancelled: cancelled);
      } finally {
        _copies.release(id);
      }
    }
    final file = await _videoWithId(id).originFile;
    if (file == null) return null;
    return hashFile(file.path, cancelled: cancelled);
  }

  @override
  Future<Uri?> playableUri(String id) async {
    if (Platform.isAndroid) {
      final url = await _videoWithId(id).getMediaUrl();
      return url == null ? null : Uri.parse(url);
    }
    if (!await _videoWithId(id).isLocallyAvailable(isOrigin: true)) return null;
    return (await _copies.acquire(id))?.uri;
  }

  @override
  void releasePlayable(String id) => _copies.release(id);

  @override
  Future<String?> originalPath(String id) async {
    // Android 10 trở xuống và iOS phải chép clip ra bộ nhớ của app mới đọc được.
    if (!Platform.isAndroid || !await supportsTrash()) return null;
    return (await _videoWithId(id).originFile)?.path;
  }

  @override
  Future<Uint8List?> loadThumbnail(String id, {bool large = false}) =>
      _photos.loadThumbnail(id, large: large);

  @override
  Future<bool> supportsTrash() => _photos.supportsTrash();

  @override
  Future<Set<String>> moveToTrash(List<String> ids) => _photos.moveToTrash(ids);
}
