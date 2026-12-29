import 'dart:typed_data';

import 'package:keepbest/core/hashing/dhash.dart';
import 'package:keepbest/core/grouping/resolved_group.dart';
import 'package:keepbest/core/photo_info.dart';
import 'package:keepbest/data/analysis_cache.dart';
import 'package:keepbest/data/photo_library.dart';
import 'package:keepbest/data/resolved_store.dart';

/// Thư viện ảnh giả để test mà không cần điện thoại.
class FakePhotoLibrary implements PhotoLibrary {
  FakePhotoLibrary({
    this.access = PhotoAccess.full,
    this.photos = const [],
    this.unreadableIds = const {},
    this.hasTrash = true,
    this.userConfirms = true,
    this.untrashableIds = const {},
    this.pixels = const {},
  });

  /// Pixel theo id ảnh. Ảnh không có ở đây là một ảnh nhỏ đen hoàn toàn.
  final Map<String, RgbaImage> pixels;

  PhotoAccess access;

  /// Ảnh trong thư viện, giả sử đã xếp mới nhất trước.
  List<PhotoInfo> photos;
  final Set<String> unreadableIds;
  final bool hasTrash;
  bool userConfirms;

  /// Ảnh không chuyển được vào thùng rác dù người dùng đồng ý.
  final Set<String> untrashableIds;

  /// Hệ thống báo lỗi khi chuyển vào thùng rác.
  bool trashFails = false;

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
    return pixels[id] ?? RgbaImage(Uint8List(9 * 8 * 4), 9, 8);
  }

  @override
  Future<Uint8List?> loadThumbnail(String id, {bool large = false}) async =>
      null;

  @override
  Future<Uint8List?> loadFullImage(String id) async => null;

  @override
  Future<bool> supportsTrash() async => hasTrash;

  @override
  Future<Set<String>> moveToTrash(List<String> ids) async {
    trashRequests.add(ids);
    if (trashFails) throw StateError('Lỗi thùng rác');
    if (!userConfirms) return {};
    final moved = ids.where((id) => !untrashableIds.contains(id)).toSet();
    photos = photos.where((photo) => !moved.contains(photo.id)).toList();
    return moved;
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

/// Danh sách nhóm đã xử lý trong bộ nhớ.
class FakeResolvedStore implements ResolvedStore {
  List<ResolvedGroup> groups = [];

  /// Giả lập máy hết bộ nhớ.
  bool broken = false;
  int _nextId = 1;
  Set<String> keptSingles = {};

  @override
  Future<List<ResolvedGroup>> load() async {
    if (broken) throw StateError('hỏng');
    return [...groups];
  }

  @override
  Future<void> add(List<GroupResolution> resolutions) async {
    if (broken) throw StateError('hỏng');
    for (final resolution in resolutions) {
      final ids = {...resolution.keptIds, ...resolution.deletedIds};
      final overlapping = groups
          .where((group) => group.keptIds.any(ids.contains))
          .toList();
      final merged = mergeResolution(overlapping, resolution);
      keptSingles = keptSingles.difference({...merged.keptIds, ...ids});
      groups = [
        ResolvedGroup(
          id: _nextId++,
          resolvedAt: DateTime(2026),
          keptIds: merged.keptIds,
          deletedCount: merged.deletedCount,
        ),
        for (final group in groups)
          if (!overlapping.contains(group)) group,
      ];
    }
  }

  @override
  Future<Set<String>> loadKeptSingles() async {
    if (broken) throw StateError('hỏng');
    return {...keptSingles};
  }

  @override
  Future<void> keepSingles(Set<String> photoIds) async {
    if (broken) throw StateError('hỏng');
    keptSingles = {...photoIds, ...keptSingles};
  }

  @override
  Future<void> removeKeptSingles(Set<String> photoIds) async {
    if (broken) throw StateError('hỏng');
    keptSingles = keptSingles.difference(photoIds);
  }

  @override
  Future<void> remove(int groupId) async {
    if (broken) throw StateError('hỏng');
    groups = groups.where((group) => group.id != groupId).toList();
  }
}
