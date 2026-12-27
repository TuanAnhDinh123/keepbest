import 'dart:typed_data';

import 'package:keepbest/core/hashing/dhash.dart';
import 'package:keepbest/core/photo_info.dart';
import 'package:keepbest/data/analysis_cache.dart';
import 'package:keepbest/data/photo_library.dart';

/// Thư viện ảnh giả để test mà không cần điện thoại.
class FakePhotoLibrary implements PhotoLibrary {
  FakePhotoLibrary({
    this.access = PhotoAccess.full,
    this.photos = const [],
    this.unreadableIds = const {},
    this.hasTrash = true,
    this.userConfirms = true,
    this.untrashableIds = const {},
  });

  PhotoAccess access;

  /// Ảnh trong thư viện, giả sử đã xếp mới nhất trước.
  List<PhotoInfo> photos;
  final Set<String> unreadableIds;
  final bool hasTrash;
  final bool userConfirms;

  /// Ảnh không chuyển được vào thùng rác dù người dùng đồng ý.
  final Set<String> untrashableIds;

  /// Số ảnh được yêu cầu ở mỗi lần đọc một trang danh sách.
  final List<int> pageSizes = [];

  /// Id các ảnh đã phải đọc pixel để phân tích.
  final List<String> analyzedIds = [];

  /// Số ảnh hệ thống báo có, `null` thì bằng số ảnh trong [photos].
  int? reportedCount;

  /// Mỗi phần tử là một lần hệ thống hỏi xác nhận.
  final List<List<String>> trashRequests = [];

  @override
  Future<PhotoAccess> requestAccess() async => access;

  @override
  Future<void> chooseMorePhotos() async {}

  @override
  Future<void> openSettings() async {}

  @override
  Future<int> countPhotos() async => reportedCount ?? photos.length;

  @override
  Future<List<PhotoInfo>> loadPhotos({
    required int start,
    required int count,
  }) async {
    pageSizes.add(count);
    return photos.skip(start).take(count).toList();
  }

  @override
  Future<int> fileSize(String id) async => 1024 * 1024;

  @override
  Future<RgbaImage?> loadSmallPixels(String id) async {
    analyzedIds.add(id);
    if (unreadableIds.contains(id)) throw StateError('Ảnh hỏng');
    return RgbaImage(Uint8List(9 * 8 * 4), 9, 8);
  }

  @override
  Future<Uint8List?> loadThumbnail(String id) async => null;

  @override
  Future<Uint8List?> loadFullImage(String id) async => null;

  @override
  Future<bool> supportsTrash() async => hasTrash;

  @override
  Future<Set<String>> moveToTrash(List<String> ids) async {
    trashRequests.add(ids);
    if (!userConfirms) return {};
    return ids.where((id) => !untrashableIds.contains(id)).toSet();
  }
}

/// Cache trong bộ nhớ, cho các test không quan tâm đến việc lưu bền.
class FakeAnalysisCache implements AnalysisCache {
  final Map<(String, int), PhotoRecord> records = {};

  @override
  Future<Map<String, PhotoRecord>> find(List<PhotoInfo> photos) async => {
    for (final photo in photos)
      photo.id: ?records[(photo.id, photo.modifiedAt)],
  };

  @override
  Future<void> save(Map<PhotoInfo, PhotoRecord> newRecords) async =>
      newRecords.forEach((photo, record) {
        records[(photo.id, photo.modifiedAt)] = record;
      });

  @override
  Future<void> removeMissing(Set<String> libraryIds) async =>
      records.removeWhere((key, _) => !libraryIds.contains(key.$1));
}
