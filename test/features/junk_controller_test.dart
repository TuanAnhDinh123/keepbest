import 'package:flutter_test/flutter_test.dart';
import 'package:keepbest/core/junk/junk_photos.dart';
import 'package:keepbest/core/photo_info.dart';
import 'package:keepbest/features/duplicates/duplicates_controller.dart';

import '../fake_photo_library.dart';

/// Ảnh chụp cách nhau một ngày và khác kích thước nên không trùng nhau.
PhotoInfo single(
  String id,
  int day, {
  bool isScreenshot = true,
  bool isFavorite = false,
}) => PhotoInfo(
  id: id,
  takenAt: DateTime(2026, 1, day),
  width: 1000 + day,
  height: 1000,
  isScreenshot: isScreenshot,
  isFavorite: isFavorite,
);

void main() {
  const shots = JunkCategory.screenshot;
  late FakePhotoLibrary library;
  late FakeAnalysisCache cache;
  late FakeResolvedStore store;
  late DuplicatesController controller;

  List<String> junk(JunkCategory category) => [
    for (final photo in controller.junkIn(category)) photo.id,
  ];
  List<String> selected(JunkCategory category) => [
    for (final photo in controller.junkSelectedIn(category)) photo.id,
  ];

  /// Như tắt app rồi mở lại và quét.
  Future<void> restartAndScan() async {
    controller = DuplicatesController(library, cache, store);
    await controller.scan();
  }

  setUp(() async {
    library = FakePhotoLibrary(
      photos: [
        single('s1', 20),
        single('s2', 19),
        single('fav', 18, isFavorite: true),
        single('dark', 17, isScreenshot: false),
        // Hai ảnh giống hệt nhau: nhóm trùng chưa duyệt.
        single('dup1', 10),
        single('dup2', 10),
      ],
    );
    cache = FakeAnalysisCache();
    store = FakeResolvedStore();
    await restartAndScan();
  });

  test('chia mục, bỏ ảnh yêu thích và nhóm trùng, không chọn sẵn', () {
    expect(controller.groups.single.photos, hasLength(2));
    expect(junk(shots), ['s1', 's2']);
    expect(junk(JunkCategory.dark), ['dark']);
    expect(junk(JunkCategory.blurry), isEmpty);
    for (final category in JunkCategory.values) {
      expect(selected(category), isEmpty);
    }
  });

  test(
    'giữ lại: không hiện ở lần quét sau, bỏ quyết định thì hiện lại',
    () async {
      controller.toggleJunk(controller.junkIn(shots).first);
      expect(await controller.keepSelectedJunk(shots), isTrue);
      expect(junk(shots), ['s2']);
      expect(library.trashRequests, isEmpty);

      await restartAndScan();
      expect(junk(shots), ['s2']);
      expect(controller.keptSingles, {'s1'});

      expect(await controller.forgetKeptSingles({'s1'}), isTrue);
      expect(junk(shots), ['s1', 's2']);
      expect(selected(shots), isEmpty);
      await restartAndScan();
      expect(junk(shots), ['s1', 's2']);
    },
  );

  test('không lưu được thì ảnh và lựa chọn giữ nguyên', () async {
    controller.toggleJunk(controller.junkIn(shots).first);
    store.broken = true;
    expect(await controller.keepSelectedJunk(shots), isFalse);
    expect(junk(shots), ['s1', 's2']);
    expect(selected(shots), ['s1']);
  });

  test('ảnh giữ từ nhóm trùng cũng không hiện ở mục linh tinh', () async {
    await controller.keepAll(controller.groups.single);
    expect(junk(shots), ['s1', 's2']);
    await restartAndScan();
    expect(junk(shots), ['s1', 's2']);

    await controller.restore(controller.resolvedGroups.single);
    expect(controller.groups, hasLength(1));
    expect(junk(shots), ['s1', 's2']);
  });

  test(
    'ảnh lẻ đã giữ mà vào nhóm trùng thì không bị chọn sẵn để xóa',
    () async {
      controller.toggleJunk(controller.junkIn(shots).first);
      await controller.keepSelectedJunk(shots);
      library.photos = [single('copy', 20), ...library.photos];
      await restartAndScan();

      final group = controller.groups.first;
      final kept = group.photos.firstWhere((p) => p.id == 's1');
      expect(controller.isSelected(group, kept), isFalse);
      expect(junk(shots), ['s2']);
    },
  );

  test(
    'chọn tất cả rồi hủy ở hộp thoại hệ thống: lựa chọn còn nguyên',
    () async {
      library.userConfirms = false;
      controller.setAllJunkSelected(shots, selected: true);
      final outcome = await controller.deleteSelectedJunk(shots);
      expect(outcome.result, DeleteResult.cancelled);
      expect(selected(shots), ['s1', 's2']);

      controller.setAllJunkSelected(shots, selected: false);
      expect(selected(shots), isEmpty);
    },
  );

  test('chỉ xóa ảnh đang chọn trong đúng mục đó', () async {
    controller.toggleJunk(controller.junkIn(shots).first);
    controller.toggleJunk(controller.junkIn(JunkCategory.dark).single);
    final outcome = await controller.deleteSelectedJunk(shots);

    expect(outcome.result, DeleteResult.done);
    expect(library.trashRequests, [
      ['s1'],
    ]);
    expect(junk(shots), ['s2']);
    expect(selected(JunkCategory.dark), ['dark']);
    expect(controller.groups, hasLength(1));
    expect(controller.resolvedGroups, isEmpty);
  });
}
