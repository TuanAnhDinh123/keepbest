import 'dart:typed_data';

import 'package:keepbest/core/videos/video_info.dart';
import 'package:keepbest/data/analysis_cache.dart';
import 'package:keepbest/data/photo_library.dart';
import 'package:keepbest/data/resolved_store.dart';
import 'package:keepbest/data/video_library.dart';

/// Thư viện clip giả. [contents] là nội dung theo id, clip không có ở đây thì
/// không đọc được.
class FakeVideoLibrary implements VideoLibrary {
  FakeVideoLibrary({
    this.access = PhotoAccess.full,
    this.videos = const [],
    this.sizes = const {},
    this.contents = const {},
  });

  PhotoAccess access;
  List<VideoInfo> videos;
  final Map<String, int> sizes;
  final Map<String, String> contents;
  Map<String, String> paths = {};
  bool userConfirms = true;
  bool hasTrash = true;
  Set<String> untrashableIds = {};

  /// Clip mà việc đọc nội dung chỉ kết thúc khi bị ngừng.
  String? endlessId;

  final List<String> sizedIds = [];
  final List<String> hashedIds = [];
  final List<List<String>> trashRequests = [];

  @override
  Future<PhotoAccess> requestAccess() async => access;

  @override
  Future<void> chooseMore() async {}

  @override
  Future<void> openSettings() async {}

  @override
  Future<int> countVideos() async => videos.length;

  @override
  Future<List<VideoInfo>> loadVideos({
    required int start,
    required int count,
  }) async => videos.skip(start).take(count).toList();

  @override
  Future<int> fileSize(String id) async {
    sizedIds.add(id);
    return sizes[id] ?? 0;
  }

  @override
  Future<String?> hashVideo(String id, {Future<void>? cancelled}) async {
    hashedIds.add(id);
    if (id == endlessId) {
      await cancelled;
      return null;
    }
    return contents[id] ?? (throw StateError('Clip hỏng'));
  }

  @override
  Future<Uri?> playableUri(String id) async => null;

  @override
  Future<String?> originalPath(String id) async => paths[id];

  @override
  void releasePlayable(String id) {}

  @override
  Future<Uint8List?> loadThumbnail(String id, {bool large = false}) async =>
      null;

  @override
  Future<bool> supportsTrash() async => hasTrash;

  @override
  Future<Set<String>> moveToTrash(List<String> ids) async {
    trashRequests.add(ids);
    if (!userConfirms) return {};
    final moved = ids.toSet().difference(untrashableIds);
    videos = videos.where((video) => !moved.contains(video.id)).toList();
    return moved;
  }
}

class FakeVideoCache implements VideoCache {
  final Map<(String, int), VideoRecord> records = {};

  @override
  Future<Map<String, VideoRecord>> findVideos(List<VideoInfo> videos) async => {
    for (final video in videos)
      video.id: ?records[(video.id, video.modifiedAt)],
  };

  @override
  Future<void> saveVideos(List<VideoInfo> videos) async {
    for (final video in videos) {
      records[(video.id, video.modifiedAt)] = (
        fileSize: video.fileSize,
        hash: video.hash,
      );
    }
  }

  @override
  Future<void> removeMissingVideos(Set<String> libraryIds) async =>
      records.removeWhere((key, _) => !libraryIds.contains(key.$1));
}

class FakeKeptVideoStore implements KeptVideoStore {
  Set<String> kept = {};
  bool broken = false;

  @override
  Future<Set<String>> loadKeptVideos() async {
    if (broken) throw StateError('hỏng');
    return {...kept};
  }

  @override
  Future<void> keepVideos(Set<String> videoIds) async {
    if (broken) throw StateError('hỏng');
    kept = {...kept, ...videoIds};
  }

  @override
  Future<void> removeKeptVideos(Set<String> videoIds) async {
    if (broken) throw StateError('hỏng');
    kept = kept.difference(videoIds);
  }
}
