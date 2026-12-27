import 'dart:typed_data';

import 'package:keepbest/core/hashing/dhash.dart';
import 'package:keepbest/core/photo_info.dart';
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

  final PhotoAccess access;

  /// Ảnh trong thư viện, giả sử đã xếp mới nhất trước.
  final List<PhotoInfo> photos;
  final Set<String> unreadableIds;
  final bool hasTrash;
  final bool userConfirms;

  /// Ảnh không chuyển được vào thùng rác dù người dùng đồng ý.
  final Set<String> untrashableIds;

  /// Giới hạn số ảnh của mỗi lần lấy ảnh (`null` = lấy hết).
  final List<int?> loadLimits = [];

  /// Mỗi phần tử là một lần hệ thống hỏi xác nhận.
  final List<List<String>> trashRequests = [];

  @override
  Future<PhotoAccess> requestAccess() async => access;

  @override
  Future<void> chooseMorePhotos() async {}

  @override
  Future<void> openSettings() async {}

  @override
  Future<List<PhotoInfo>> loadPhotos({int? limit}) async {
    loadLimits.add(limit);
    return (limit == null ? photos : photos.take(limit)).toList();
  }

  @override
  Future<int> fileSize(String id) async => 1024 * 1024;

  @override
  Future<RgbaImage?> loadSmallPixels(String id) async {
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
