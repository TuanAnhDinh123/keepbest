import 'package:flutter_test/flutter_test.dart';
import 'package:keepbest/core/videos/video_info.dart';
import 'package:keepbest/core/videos/video_suggestions.dart';

VideoInfo video(
  String id, {
  int size = 100,
  Duration? duration = const Duration(seconds: 10),
  int day = 1,
  String? hash,
  bool isFavorite = false,
  bool isLocal = true,
}) => VideoInfo(
  id: id,
  takenAt: DateTime(2026, 1, day),
  duration: duration,
  fileSize: size,
  hash: hash,
  isFavorite: isFavorite,
  isLocal: isLocal,
);

List<String> ids(Iterable<VideoInfo> videos) => [for (final v in videos) v.id];

void main() {
  test('sắp xếp: nặng nhất trước, bằng nhau thì mới hơn trước', () {
    final input = [
      video('unknown', size: 0),
      video('old', size: 50, day: 1),
      video('big', size: 900),
      video('new', size: 50, day: 2),
    ];
    expect(ids(sortBySize(input)), ['big', 'new', 'old', 'unknown']);
    expect(input.first.id, 'unknown', reason: 'không đổi danh sách gốc');
  });

  test('chỉ phải đọc clip cùng cả dung lượng lẫn thời lượng, có trên máy', () {
    final candidates = duplicateCandidates([
      video('a'),
      video('b'),
      video('otherSize', size: 101),
      video('otherLength', duration: const Duration(seconds: 11)),
      video('cloud', isLocal: false),
      video('noSize1', size: 0),
      video('noSize2', size: 0),
    ]);
    expect(ids(candidates), ['a', 'b']);
  });

  test('trùng khi cùng hash; cùng dung lượng mà khác nội dung thì không', () {
    final groups = suggestDuplicates([
      video('a', hash: 'x'),
      video('b', hash: 'x'),
      video('c', hash: 'y'),
      video('unread'),
    ]);
    expect(ids(groups.single.videos), ['a', 'b']);
    expect(groups.single.protectedCount, 0);
  });

  test('clip trùng: bỏ bản yêu thích và bản đã giữ, còn lại vẫn gợi ý', () {
    final videos = [
      video('fav', hash: 'x', isFavorite: true),
      video('kept', hash: 'x'),
      video('open', hash: 'x'),
    ];
    final group = suggestDuplicates(videos, keptIds: {'kept'}).single;
    expect(ids(group.videos), ['open']);
    expect(group.protectedCount, 2);
    expect(suggestDuplicates(videos, keptIds: {'kept', 'open'}), isEmpty);
  });

  test('clip ngắn: dưới 3 giây, không tính yêu thích, đã giữ, không rõ', () {
    final short = suggestShort(
      [
        video('zero', duration: Duration.zero),
        video('two', duration: const Duration(seconds: 2)),
        video('limit', duration: shortVideoLimit),
        video('unknown', duration: null),
        video('fav', duration: Duration.zero, isFavorite: true),
        video('kept', duration: Duration.zero),
      ],
      keptIds: {'kept'},
    );
    expect(ids(short), ['zero', 'two']);
    expect(shortVideoLimit, const Duration(seconds: 3));
  });

  test('cảnh báo chỉ khi chọn hết mọi bản, tính cả bản yêu thích', () {
    final videos = [
      video('a', hash: 'x'),
      video('b', hash: 'x'),
      video('fav', hash: 'x', isFavorite: true),
      video('single', hash: 'y'),
    ];
    expect(fullySelectedCopies(videos, {'a', 'b', 'single'}), isEmpty);
    expect(ids(fullySelectedCopies(videos, {'a', 'b', 'fav'}).single), [
      'a',
      'b',
      'fav',
    ]);
  });
}
