import 'package:flutter_test/flutter_test.dart';
import 'package:keepbest/core/photo_info.dart';
import 'package:keepbest/data/photo_library.dart';
import 'package:keepbest/features/duplicates/duplicates_controller.dart';

import '../fake_photo_library.dart';

List<PhotoInfo> similarPhotos(int count) => [
  for (var i = 0; i < count; i++)
    PhotoInfo(
      id: '$i',
      takenAt: DateTime(2026),
      width: i == 0 ? 200 : 100,
      height: 100,
    ),
];

/// Hai nhóm cách xa nhau về thời gian và kích thước: a0 và b0 là tấm giữ.
/// Trong mỗi nhóm, ảnh đứng trước chụp sau vài giây (mới nhất trước).
List<PhotoInfo> twoGroups() => [
  for (final (i, (id, width)) in [
    ('a0', 200),
    ('a1', 100),
    ('a2', 100),
  ].indexed)
    PhotoInfo(
      id: id,
      takenAt: DateTime(2026, 2, 1, 0, 0, 10 - i),
      width: width,
      height: 100,
    ),
  for (final (i, (id, width)) in [
    ('b0', 400),
    ('b1', 300),
    ('b2', 300),
  ].indexed)
    PhotoInfo(
      id: id,
      takenAt: DateTime(2026, 1, 1, 0, 0, 10 - i),
      width: width,
      height: 300,
    ),
];

List<String> ids(Iterable<PhotoInfo> photos) => [for (final p in photos) p.id];

void main() {
  test('quét xong gom nhóm, báo tiến độ và bỏ qua ảnh hỏng', () async {
    final controller = DuplicatesController(
      FakePhotoLibrary(photos: similarPhotos(45), unreadableIds: {'7'}),
    );
    final progress = <int>{};
    controller.addListener(() => progress.add(controller.scannedCount));

    await controller.scan(ScanScope.all);

    expect(controller.phase, ScanPhase.done);
    expect(progress, {0, 20, 40, 45});
    expect(controller.unreadableCount, 1);
    expect(controller.groups.single.photos, hasLength(44));
    expect(controller.groups.single.keeper.id, '0');
    expect(controller.selectedPhotos, hasLength(43));
  });

  test(
    'phạm vi quét: gần nhất lấy tối đa 1.200 ảnh, quét hết thì không giới hạn',
    () async {
      final library = FakePhotoLibrary(photos: similarPhotos(3));
      final controller = DuplicatesController(library);

      await controller.scan(ScanScope.recent);
      await controller.scan(ScanScope.all);

      expect(DuplicatesController.recentScanLimit, 1200);
      expect(library.loadLimits, [1200, null]);
      expect(controller.scope, ScanScope.all);
    },
  );

  test('không có quyền thì không quét', () async {
    final controller = DuplicatesController(
      FakePhotoLibrary(access: PhotoAccess.denied, photos: similarPhotos(2)),
    );
    await controller.scan(ScanScope.recent);
    expect(controller.phase, ScanPhase.denied);
    expect(controller.groups, isEmpty);
  });

  test('xóa gom vào một lần xác nhận và giữ lại một tấm', () async {
    final library = FakePhotoLibrary(photos: similarPhotos(3));
    final controller = DuplicatesController(library);
    await controller.scan(ScanScope.recent);

    final outcome = await controller.deleteSelected();
    expect(outcome.result, DeleteResult.done);
    expect(ids(outcome.deleted), ['1', '2']);
    expect(library.trashRequests, [
      ['1', '2'],
    ]);
    expect(controller.groups, isEmpty);
    expect(controller.totalCount, 1);
  });

  test('người dùng hủy thì danh sách giữ nguyên', () async {
    final controller = DuplicatesController(
      FakePhotoLibrary(photos: similarPhotos(3), userConfirms: false),
    );
    await controller.scan(ScanScope.recent);

    expect((await controller.deleteSelected()).result, DeleteResult.cancelled);
    expect(controller.selectedPhotos, hasLength(2));
  });

  test('máy không có thùng rác thì không xóa gì', () async {
    final library = FakePhotoLibrary(photos: similarPhotos(3), hasTrash: false);
    final controller = DuplicatesController(library);
    await controller.scan(ScanScope.recent);

    expect(
      (await controller.deleteSelected()).result,
      DeleteResult.unsupported,
    );
    expect(library.trashRequests, isEmpty);
  });

  group('xóa theo nhóm', () {
    test(
      'chỉ xóa ảnh đang chọn trong nhóm đó, giữ lựa chọn ở nhóm khác',
      () async {
        final library = FakePhotoLibrary(photos: twoGroups());
        final controller = DuplicatesController(library);
        await controller.scan(ScanScope.recent);
        expect(controller.groups, hasLength(2));
        final [first, second] = controller.groups;
        controller.toggle(second, second.photos.last); // bỏ chọn b2

        final outcome = await controller.deleteGroup(first);

        expect(outcome.result, DeleteResult.done);
        expect(library.trashRequests, [
          ['a1', 'a2'],
        ]);
        expect(controller.groups, hasLength(1));
        expect(ids(controller.groups.single.photos), ['b0', 'b1', 'b2']);
        expect(ids(controller.selectedPhotos), ['b1']);
        expect(controller.totalCount, 4);
      },
    );

    test('người dùng hủy thì giữ nguyên nhóm', () async {
      final library = FakePhotoLibrary(
        photos: twoGroups(),
        userConfirms: false,
      );
      final controller = DuplicatesController(library);
      await controller.scan(ScanScope.recent);

      final outcome = await controller.deleteGroup(controller.groups.first);

      expect(outcome.result, DeleteResult.cancelled);
      expect(controller.groups, hasLength(2));
      expect(ids(controller.selectedPhotos), ['a1', 'a2', 'b1', 'b2']);
      expect(controller.totalCount, 6);
    });

    test('chỉ xóa được một phần thì chỉ bỏ ảnh đã xóa', () async {
      final library = FakePhotoLibrary(
        photos: twoGroups(),
        untrashableIds: {'a2'},
      );
      final controller = DuplicatesController(library);
      await controller.scan(ScanScope.recent);

      final outcome = await controller.deleteGroup(controller.groups.first);

      expect(outcome.result, DeleteResult.partial);
      expect(ids(outcome.deleted), ['a1']);
      expect(outcome.failedCount, 1);
      expect(controller.groups, hasLength(2));
      expect(ids(controller.groups.first.photos), ['a0', 'a2']);
      expect(ids(controller.selectedPhotos), ['a2', 'b1', 'b2']);
      expect(controller.totalCount, 5);
    });
  });
}
