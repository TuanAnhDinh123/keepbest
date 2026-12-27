import 'package:flutter_test/flutter_test.dart';
import 'package:keepbest/core/videos/video_info.dart';
import 'package:keepbest/data/photo_library.dart';
import 'package:keepbest/features/duplicates/duplicates_controller.dart'
    show DeleteResult;
import 'package:keepbest/features/videos/videos_controller.dart';

import '../fake_video_library.dart';

VideoInfo video(
  String id, {
  int seconds = 10,
  int modifiedAt = 1,
  bool isFavorite = false,
  bool isLocal = true,
}) => VideoInfo(
  id: id,
  takenAt: DateTime(2026),
  duration: Duration(seconds: seconds),
  modifiedAt: modifiedAt,
  isFavorite: isFavorite,
  isLocal: isLocal,
);

List<String> ids(Iterable<VideoInfo> videos) => [for (final v in videos) v.id];

void main() {
  late FakeVideoLibrary library;
  late FakeVideoCache cache;
  late FakeKeptVideoStore store;
  late VideosController controller;

  /// Như tắt app rồi mở lại và vào phần Clip.
  Future<void> restart() async {
    library.sizedIds.clear();
    library.hashedIds.clear();
    controller = VideosController(library, cache, store);
    await controller.load();
  }

  VideoInfo find(String id) => controller.videos.firstWhere((v) => v.id == id);

  setUp(() async {
    library = FakeVideoLibrary(
      videos: [
        video('short', seconds: 1),
        video('copy1'),
        video('copy2'),
        video('sameSize'),
        video('big', seconds: 60),
        video('cloud', isLocal: false),
      ],
      sizes: {
        'short': 1,
        'copy1': 50,
        'copy2': 50,
        'sameSize': 50,
        'big': 900,
        'cloud': 50,
      },
      contents: {'copy1': 'x', 'copy2': 'x', 'sameSize': 'y'},
    );
    cache = FakeVideoCache();
    store = FakeKeptVideoStore();
    await restart();
  });

  test('xếp theo dung lượng, gợi ý đúng, không chọn sẵn', () {
    expect(controller.videos.first.id, 'big');
    expect(ids(controller.duplicates.single.videos), ['copy1', 'copy2']);
    expect(ids(controller.shortVideos), ['short']);
    expect(controller.selectedVideos, isEmpty);
    expect(library.hashedIds, ['copy1', 'copy2', 'sameSize']);
  });

  test('clip trên đám mây: không đọc gì, ghi là chưa kiểm tra', () {
    expect(library.sizedIds, isNot(contains('cloud')));
    expect(library.hashedIds, isNot(contains('cloud')));
    expect(controller.isUnchecked(find('cloud')), isTrue);
    expect(controller.uncheckedCount, 1);
  });

  test('lần sau dùng cache, chỉ đọc lại clip đã sửa', () async {
    await restart();
    expect(library.sizedIds, isEmpty);
    expect(library.hashedIds, isEmpty);
    expect(controller.duplicates, hasLength(1));

    library.videos = [
      for (final v in library.videos)
        v.id == 'copy2' ? video('copy2', modifiedAt: 2) : v,
    ];
    await restart();
    expect(library.sizedIds, ['copy2']);
    expect(library.hashedIds, ['copy2']);
  });

  test('đã giữ thì không gợi ý lại, bỏ giữ thì gợi ý lại', () async {
    for (final id in ['short', 'copy1', 'copy2']) {
      controller.toggle(find(id));
    }
    expect(await controller.keepSelected(), isTrue);
    expect(controller.selectedVideos, isEmpty);
    await restart();
    expect(controller.duplicates, isEmpty);
    expect(controller.shortVideos, isEmpty);
    expect(controller.keptVideos, hasLength(3));
    expect(controller.videos, hasLength(6));

    expect(await controller.forgetKept(find('short')), isTrue);
    expect(ids(controller.shortVideos), ['short']);
  });

  test('không lưu được quyết định giữ thì lựa chọn còn nguyên', () async {
    controller.toggle(find('short'));
    store.broken = true;
    expect(await controller.keepSelected(), isFalse);
    expect(ids(controller.selectedVideos), ['short']);
    expect(ids(controller.shortVideos), ['short']);
  });

  test('xóa: hủy thì giữ lựa chọn, xóa một phần thì báo đúng', () async {
    controller
      ..toggle(find('copy1'))
      ..toggle(find('copy2'));
    expect(controller.fullySelected, hasLength(1));
    library.userConfirms = false;
    expect((await controller.deleteSelected()).result, DeleteResult.cancelled);
    expect(controller.selectedVideos, hasLength(2));

    library
      ..userConfirms = true
      ..untrashableIds = {'copy2'};
    final outcome = await controller.deleteSelected();
    expect(outcome.result, DeleteResult.partial);
    expect(ids(outcome.deleted), ['copy1']);
    expect(outcome.failedCount, 1);
    expect(ids(controller.selectedVideos), ['copy2']);
    expect(controller.duplicates, isEmpty);
  });

  test('Android cũ không có thùng rác thì không xóa', () async {
    controller.toggle(find('short'));
    library.hasTrash = false;
    expect(
      (await controller.deleteSelected()).result,
      DeleteResult.unsupported,
    );
    expect(library.trashRequests, isEmpty);
  });

  test('đang so thì khóa xóa; bấm dừng thì giữ phần đã so', () async {
    cache.records.clear();
    library.endlessId = 'copy2';
    controller = VideosController(library, cache, store);
    final loading = controller.load();
    while (controller.checkedCount < 1) {
      await Future<void>.delayed(Duration.zero);
    }
    expect(controller.checking, isTrue);
    controller.toggle(find('short'));
    expect((await controller.deleteSelected()).result, DeleteResult.cancelled);
    expect(library.trashRequests, isEmpty);

    controller.stopChecking();
    await loading;
    expect(controller.checking, isFalse);
    expect(controller.isUnchecked(find('copy1')), isFalse);
    expect(controller.isUnchecked(find('copy2')), isTrue);

    library.endlessId = null;
    await controller.checkDuplicates();
    expect(controller.duplicates, hasLength(1));
  });

  test('clip hỏng không làm dừng cả lượt', () async {
    cache.records.clear();
    library.contents.remove('copy1');
    await restart();
    expect(controller.phase, VideosPhase.ready);
    expect(controller.isUnchecked(find('copy1')), isTrue);
    expect(controller.isUnchecked(find('copy2')), isFalse);
  });

  test('bị từ chối quyền', () async {
    library.access = PhotoAccess.denied;
    await restart();
    expect(controller.phase, VideosPhase.denied);
  });
}
