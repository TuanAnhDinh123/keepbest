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
      FakeAnalysisCache(),
      FakeResolvedStore(),
    );
    final progress = <int>{};
    controller.addListener(() => progress.add(controller.scannedCount));

    await controller.scan();

    expect(controller.phase, ScanPhase.done);
    expect(progress, {0, 20, 40, 45});
    expect(controller.unreadableCount, 1);
    expect(controller.groups.single.photos, hasLength(44));
    expect(controller.groups.single.suggested.id, '0');
    expect(controller.selectedPhotos, hasLength(43));
  });

  test('dừng giữa chừng thì hiện kết quả phần đã xử lý', () async {
    final controller = DuplicatesController(
      FakePhotoLibrary(photos: similarPhotos(45)),
      FakeAnalysisCache(),
      FakeResolvedStore(),
    );
    controller.addListener(() {
      if (controller.scannedCount == 20) controller.stopScan();
    });

    await controller.scan();

    expect(controller.phase, ScanPhase.done);
    expect((controller.scannedCount, controller.totalCount), (20, 45));
    expect(controller.groups.single.photos, hasLength(20));
  });

  test('dừng khi chưa xử lý ảnh nào thì về màn hình đầu', () async {
    final controller = DuplicatesController(
      FakePhotoLibrary(photos: similarPhotos(3)),
      FakeAnalysisCache(),
      FakeResolvedStore(),
    );
    final scan = controller.scan();
    controller.stopScan();
    await scan;
    expect(controller.phase, ScanPhase.idle);
  });

  test('kéo ngưỡng liên tục thì dùng ngưỡng cuối, chưa cho xóa', () async {
    final library = FakePhotoLibrary(photos: similarPhotos(3));
    final controller = DuplicatesController(
      library,
      FakeAnalysisCache(),
      FakeResolvedStore(),
    );
    await controller.scan();

    final changes = [controller.setThreshold(3), controller.setThreshold(12)];
    expect(controller.busy, isTrue);
    expect((await controller.deleteSelected()).result, DeleteResult.cancelled);
    expect(library.trashRequests, isEmpty);

    await Future.wait(changes);
    expect(controller.busy, isFalse);
    expect(controller.threshold, 12);
    expect(controller.groups, hasLength(1));
  });
  test('không có quyền thì không quét', () async {
    final controller = DuplicatesController(
      FakePhotoLibrary(access: PhotoAccess.denied, photos: similarPhotos(2)),
      FakeAnalysisCache(),
      FakeResolvedStore(),
    );
    await controller.scan();
    expect(controller.phase, ScanPhase.denied);
    expect(controller.groups, isEmpty);
  });

  test('xóa gom vào một lần xác nhận và giữ lại một tấm', () async {
    final library = FakePhotoLibrary(photos: similarPhotos(3));
    final controller = DuplicatesController(
      library,
      FakeAnalysisCache(),
      FakeResolvedStore(),
    );
    await controller.scan();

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
      FakeAnalysisCache(),
      FakeResolvedStore(),
    );
    await controller.scan();

    expect((await controller.deleteSelected()).result, DeleteResult.cancelled);
    expect(controller.selectedPhotos, hasLength(2));
  });

  test('máy không có thùng rác thì không xóa gì', () async {
    final library = FakePhotoLibrary(photos: similarPhotos(3), hasTrash: false);
    final controller = DuplicatesController(
      library,
      FakeAnalysisCache(),
      FakeResolvedStore(),
    );
    await controller.scan();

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
        final controller = DuplicatesController(
          library,
          FakeAnalysisCache(),
          FakeResolvedStore(),
        );
        await controller.scan();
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
      final controller = DuplicatesController(
        library,
        FakeAnalysisCache(),
        FakeResolvedStore(),
      );
      await controller.scan();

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
      final controller = DuplicatesController(
        library,
        FakeAnalysisCache(),
        FakeResolvedStore(),
      );
      await controller.scan();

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

  group('nhóm đã xử lý', () {
    late FakePhotoLibrary library;
    late FakeResolvedStore store;

    /// Quét bằng controller mới, giống như mở lại app.
    Future<DuplicatesController> openAndScan() async {
      final controller = DuplicatesController(
        library,
        FakeAnalysisCache(),
        store,
      );
      await controller.scan();
      return controller;
    }

    PhotoInfo newPhoto(String id, {int width = 50}) => PhotoInfo(
      id: id,
      takenAt: DateTime(2026, 2, 1, 0, 0, 11),
      width: width,
      height: 100,
    );

    setUp(() {
      library = FakePhotoLibrary(photos: twoGroups());
      store = FakeResolvedStore();
    });

    test('xóa hết cả nhóm: chỉ ghi số ảnh đã xóa', () async {
      final controller = await openAndScan();
      final group = controller.groups.first;
      controller.selectAll(group);
      expect(controller.isAllSelected(group), isTrue);
      expect(library.trashRequests, isEmpty);

      final outcome = await controller.deleteGroup(group);

      expect(outcome.result, DeleteResult.done);
      expect(library.trashRequests, [
        ['a0', 'a1', 'a2'],
      ]);
      expect(controller.groups, hasLength(1));
      expect(controller.resolvedGroups.single.keptIds, isEmpty);
      expect(controller.resolvedGroups.single.deletedCount, 3);
    });

    test('giữ nhiều tấm: quét lại không hiện nhóm đó nữa', () async {
      final controller = await openAndScan();
      final group = controller.groups.first;
      controller.toggle(group, group.photos[1]); // giữ thêm a1
      await controller.deleteGroup(group);
      expect(store.groups.single.keptIds, {'a0', 'a1'});
      expect(store.groups.single.deletedCount, 1);

      final reopened = await openAndScan();
      expect(ids(reopened.groups.single.photos), ['b0', 'b1', 'b2']);
      // Gom nhóm lại ở ngưỡng khác cũng không hiện lại.
      await reopened.setThreshold(12);
      expect(ids(reopened.groups.single.photos), ['b0', 'b1', 'b2']);
    });

    test('giữ tất cả: không xóa gì, quét lại không hiện nữa', () async {
      final controller = await openAndScan();
      expect(await controller.keepAll(controller.groups.first), isTrue);

      expect(library.trashRequests, isEmpty);
      expect(controller.groups, hasLength(1));
      expect(store.groups.single.keptIds, {'a0', 'a1', 'a2'});
      expect((await openAndScan()).groups, hasLength(1));
    });

    test('hủy, lỗi hoặc máy không hỗ trợ thì chưa coi là đã xử lý', () async {
      library.userConfirms = false;
      var controller = await openAndScan();
      controller.selectAll(controller.groups.first);
      final cancelled = await controller.deleteSelected();
      expect(cancelled.result, DeleteResult.cancelled);
      expect(controller.groups, hasLength(2));
      expect(controller.isAllSelected(controller.groups.first), isTrue);

      library
        ..userConfirms = true
        ..trashFails = true;
      final failed = await controller.deleteSelected();
      expect(failed.result, DeleteResult.failed);
      expect(controller.groups, hasLength(2));

      library = FakePhotoLibrary(photos: twoGroups(), hasTrash: false);
      controller = await openAndScan();
      await controller.deleteSelected();
      expect(controller.groups, hasLength(2));
      expect(store.groups, isEmpty);
    });

    test('xóa một phần: nhóm xong thì xử lý xong, nhóm lỗi ở lại', () async {
      library = FakePhotoLibrary(photos: twoGroups(), untrashableIds: {'a2'});
      final controller = await openAndScan();
      controller.selectAll(controller.groups.first);

      final outcome = await controller.deleteSelected();

      expect(outcome.result, DeleteResult.partial);
      // Chỉ còn một ảnh nhưng nhóm vẫn phải ở lại vì chưa xử lý xong.
      expect(ids(controller.groups.single.photos), ['a2']);
      expect(store.groups.single.keptIds, {'b0'});

      // Đổi ý giữ tấm còn lại: vẫn tính đủ hai ảnh đã xóa trước đó.
      await controller.keepAll(controller.groups.single);
      expect(controller.groups, isEmpty);
      expect(store.groups.first.keptIds, {'a2'});
      expect(store.groups.first.deletedCount, 2);
    });

    test('ảnh mới giống ảnh đã giữ thì hiện lại và đánh dấu', () async {
      var controller = await openAndScan();
      await controller.deleteGroup(controller.groups.first); // còn a0
      library.photos = [newPhoto('new'), ...library.photos];

      controller = await openAndScan();
      final group = controller.groups.first;
      expect(ids(group.photos), ['new', 'a0']);
      final [added, kept] = group.photos;
      expect(controller.isNew(group, added), isTrue);
      expect(controller.wasKept(added), isFalse);
      expect(controller.isNew(group, kept), isFalse);
      expect(controller.wasKept(kept), isTrue);
      expect(ids(controller.selectedIn(group)), ['new']);
      expect(controller.groups.last.photos.any(controller.wasKept), isFalse);

      // Xử lý lần nữa thì gộp với nhóm cũ, không tạo nhóm trùng.
      await controller.deleteGroup(group);
      expect(store.groups.single.keptIds, {'a0'});
      expect(store.groups.single.deletedCount, 3);
    });

    test('ảnh mới đẹp hơn: đề xuất giữ, ảnh đã giữ không bị chọn', () async {
      var controller = await openAndScan();
      await controller.deleteGroup(controller.groups.first);
      library.photos = [newPhoto('new', width: 900), ...library.photos];

      controller = await openAndScan();
      final group = controller.groups.first;
      expect(group.suggested.id, 'new');
      expect(controller.selectedIn(group), isEmpty);
    });

    test('đưa lại vào danh sách duyệt với đề xuất ban đầu', () async {
      final controller = await openAndScan();
      await controller.keepAll(controller.groups.first);

      final restored = await controller.restore(
        controller.resolvedGroups.single,
      );

      expect(restored, isTrue);
      expect(store.groups, isEmpty);
      expect(controller.groups, hasLength(2));
      expect(ids(controller.selectedIn(controller.groups.first)), ['a1', 'a2']);
    });

    test('không lưu được thì báo lại và không mất nhóm', () async {
      final controller = await openAndScan();
      store.broken = true;

      expect(await controller.keepAll(controller.groups.first), isFalse);
      expect(controller.groups, hasLength(2));

      final outcome = await controller.deleteGroup(controller.groups.first);
      expect(outcome.result, DeleteResult.done);
      expect(outcome.resolvedSaved, isFalse);

      final reopened = await openAndScan();
      expect(reopened.phase, ScanPhase.done);
      expect(reopened.resolvedLoadFailed, isTrue);
    });
  });
}
