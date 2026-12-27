import 'package:keepbest/core/videos/video_info.dart';

/// Clip ngắn hơn mức này thì được gợi ý xóa. Đúng bằng mức này thì không.
const shortVideoLimit = Duration(seconds: 3);

/// Các clip có nội dung y hệt nhau.
class DuplicateVideos {
  const DuplicateVideos({required this.videos, required this.protectedCount});

  /// Các bản được gợi ý, không gồm bản yêu thích và bản đã quyết định giữ.
  final List<VideoInfo> videos;

  /// Số bản khác không được gợi ý vì là yêu thích hoặc đã quyết định giữ.
  final int protectedCount;
}

/// Xếp clip nặng nhất lên đầu. Cùng dung lượng thì clip mới hơn đứng trước.
List<VideoInfo> sortBySize(Iterable<VideoInfo> videos) =>
    [...videos]..sort((a, b) {
      final bySize = b.fileSize.compareTo(a.fileSize);
      if (bySize != 0) return bySize;
      final byDate = b.takenAt.compareTo(a.takenAt);
      return byDate != 0 ? byDate : a.id.compareTo(b.id);
    });

/// Các clip phải đọc nội dung mới biết có trùng hay không: có clip khác cùng
/// dung lượng và thời lượng, đang nằm trên máy.
List<VideoInfo> duplicateCandidates(Iterable<VideoInfo> videos) => [
  for (final group in _groupBy(
    videos.where((video) => video.isLocal && video.fileSize > 0),
    (video) => (video.fileSize, video.duration),
  ))
    ...group,
];

/// Mọi bộ clip y hệt nhau, gồm cả bản yêu thích và bản đã quyết định giữ.
List<List<VideoInfo>> identicalVideos(Iterable<VideoInfo> videos) => _groupBy(
  videos.where((video) => video.hash != null),
  (video) => (video.fileSize, video.hash),
);

/// Các bộ clip trùng để gợi ý, bỏ những bộ không còn bản nào cần quyết định.
List<DuplicateVideos> suggestDuplicates(
  Iterable<VideoInfo> videos, {
  Set<String> keptIds = const {},
}) {
  final result = <DuplicateVideos>[];
  for (final copies in identicalVideos(videos)) {
    final open = copies.where((v) => _canSuggest(v, keptIds)).toList();
    if (open.isEmpty) continue;
    result.add(
      DuplicateVideos(
        videos: open,
        protectedCount: copies.length - open.length,
      ),
    );
  }
  return result;
}

/// Các clip quá ngắn. Clip không rõ thời lượng thì bỏ qua.
List<VideoInfo> suggestShort(
  Iterable<VideoInfo> videos, {
  Set<String> keptIds = const {},
}) => [
  for (final video in videos)
    if (video.duration case final duration?
        when duration < shortVideoLimit && _canSuggest(video, keptIds))
      video,
];

/// Các bộ clip trùng mà mọi bản, kể cả bản yêu thích, đều nằm trong
/// [selectedIds]: xóa xong thì không còn bản nào.
List<List<VideoInfo>> fullySelectedCopies(
  Iterable<VideoInfo> videos,
  Set<String> selectedIds,
) => [
  for (final copies in identicalVideos(videos))
    if (copies.every((video) => selectedIds.contains(video.id))) copies,
];

bool _canSuggest(VideoInfo video, Set<String> keptIds) =>
    !video.isFavorite && !keptIds.contains(video.id);

/// Các nhóm từ 2 clip trở lên có cùng khóa, giữ nguyên thứ tự.
List<List<VideoInfo>> _groupBy(
  Iterable<VideoInfo> videos,
  Object Function(VideoInfo video) keyOf,
) {
  final groups = <Object, List<VideoInfo>>{};
  for (final video in videos) {
    groups.putIfAbsent(keyOf(video), () => []).add(video);
  }
  return groups.values.where((group) => group.length > 1).toList();
}
