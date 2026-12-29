import 'package:flutter_test/flutter_test.dart';
import 'package:keepbest/core/grouping/resolved_group.dart';
import 'package:keepbest/core/photo_info.dart';
import 'package:keepbest/data/photo_library.dart';
import 'package:keepbest/features/duplicates/photo_tile.dart';
import 'package:keepbest/features/duplicates/photo_viewer_page.dart';
import 'package:keepbest/features/junk/selectable_photo_grid.dart';
import 'package:keepbest/main.dart';
import 'package:keepbest/ui/strings.dart';
import 'package:material_ui/material_ui.dart';

import 'fake_photo_library.dart';
import 'fake_video_library.dart';

Widget keepbestApp(FakePhotoLibrary library) => KeepbestApp(
  library: library,
  cache: FakeAnalysisCache(),
  resolvedStore: FakeResolvedStore(),
  videoLibrary: FakeVideoLibrary(),
  videoCache: FakeVideoCache(),
  keptVideoStore: FakeKeptVideoStore(),
);

/// Ba ảnh giống nhau: ảnh đầu tiên là tấm giữ, hai ảnh sau được chọn sẵn để xóa.
List<PhotoInfo> threeSimilar() => [
  for (var i = 0; i < 3; i++)
    PhotoInfo(
      id: '$i',
      takenAt: DateTime(2026, 1, 1, 0, 0, 10 - i),
      width: i == 0 ? 200 : 100,
      height: 100,
    ),
];

/// Ba ảnh lẻ chụp cách xa nhau: hai ảnh chụp màn hình và một ảnh đen.
List<PhotoInfo> singles() => [
  for (final (i, id) in ['s1', 's2', 'dark'].indexed)
    PhotoInfo(
      id: id,
      takenAt: DateTime(2026, 1, 10 - i),
      width: 1000 + i,
      height: 1000,
      isScreenshot: id != 'dark',
    ),
];

Future<void> scanLibrary(WidgetTester tester) async {
  await tester.tap(find.text(Strings.scan));
  await tester.pump();
  await waitForScan(tester);
}

bool isScanning() =>
    find.text(Strings.stop).evaluate().isNotEmpty ||
    find.text(Strings.stopping).evaluate().isNotEmpty;

Future<void> waitForScan(WidgetTester tester) async {
  // Dấu vân tay được tính trong isolate thật, phải chờ bằng thời gian thật.
  for (var i = 0; i < 100; i++) {
    if (!isScanning()) break;
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

Finder tile(int index) => find.byType(PhotoTile).at(index);

/// Màn hình cỡ điện thoại, đủ cao để thấy trọn nhóm ảnh đầu tiên.
void usePhoneScreen(WidgetTester tester) {
  tester.view
    ..physicalSize = const Size(400, 1000)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('bị từ chối quyền thì hiện hướng dẫn mở Cài đặt', (tester) async {
    usePhoneScreen(tester);
    await tester.pumpWidget(
      keepbestApp(FakePhotoLibrary(access: PhotoAccess.denied)),
    );
    expect(find.text(Strings.scan), findsOneWidget);

    await scanLibrary(tester);

    expect(find.text(Strings.accessDenied), findsOneWidget);
    expect(find.text(Strings.openSettings), findsOneWidget);
  });

  testWidgets('không có ảnh giống nhau thì không hiện nút xóa', (tester) async {
    usePhoneScreen(tester);
    await tester.pumpWidget(keepbestApp(FakePhotoLibrary()));
    await scanLibrary(tester);

    expect(find.text(Strings.noGroups), findsOneWidget);
    expect(find.text(Strings.nothingSelected), findsNothing);
  });

  testWidgets('bấm Quét là quét ngay, có tiến độ và nút dừng', (tester) async {
    usePhoneScreen(tester);
    await tester.pumpWidget(
      keepbestApp(FakePhotoLibrary(photos: threeSimilar())),
    );
    await tester.tap(find.text(Strings.scan));
    await tester.pump();
    expect(find.text(Strings.scanning(0, 3)), findsOneWidget);

    await tester.tap(find.text(Strings.stop));
    await tester.pump();
    expect(find.text(Strings.stopping), findsOneWidget);
    await waitForScan(tester);
    expect(isScanning(), isFalse);
  });

  testWidgets('chạm ảnh để đổi giữ/xóa, chạm kính lúp để xem lớn', (
    tester,
  ) async {
    usePhoneScreen(tester);
    await tester.pumpWidget(
      keepbestApp(FakePhotoLibrary(photos: threeSimilar())),
    );
    await scanLibrary(tester);
    expect(find.byTooltip(Strings.deleteGroupButton(2)), findsOneWidget);

    await tester.tap(tile(1));
    await tester.pumpAndSettle();
    expect(find.byType(PhotoViewerPage), findsNothing);
    expect(find.byTooltip(Strings.deleteGroupButton(1)), findsOneWidget);

    await tester.tap(
      find.descendant(of: tile(2), matching: find.byIcon(Icons.open_in_full)),
    );
    await tester.pumpAndSettle();
    expect(find.byType(PhotoViewerPage), findsOneWidget);
    expect(find.text('3/3'), findsOneWidget);
  });

  testWidgets('chọn trong màn hình xem đồng bộ với danh sách nhóm', (
    tester,
  ) async {
    usePhoneScreen(tester);
    await tester.pumpWidget(
      keepbestApp(FakePhotoLibrary(photos: threeSimilar())),
    );
    await scanLibrary(tester);
    await tester.tap(
      find.descendant(of: tile(0), matching: find.byIcon(Icons.open_in_full)),
    );
    await tester.pumpAndSettle();

    // Tấm được đề xuất giữ cũng chọn xóa được.
    expect(find.byTooltip(Strings.keeping), findsOneWidget);
    await tester.tap(find.byTooltip(Strings.markDelete));
    await tester.pumpAndSettle();
    expect(find.byTooltip(Strings.markedDelete), findsOneWidget);

    await tester.fling(find.byType(PageView), const Offset(-400, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.text('2/3'), findsOneWidget);
    await tester.tap(find.byTooltip(Strings.keepThis));
    await tester.pumpAndSettle();
    expect(find.byTooltip(Strings.keeping), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    final tiles = tester.widgetList<PhotoTile>(find.byType(PhotoTile));
    expect([for (final t in tiles) t.isSelected], [true, false, true]);
    expect([for (final t in tiles) t.isSuggested], [true, false, false]);
  });

  testWidgets('xóa xong thì nhóm rời danh sách, không cảnh báo xóa hết', (
    tester,
  ) async {
    usePhoneScreen(tester);
    final library = FakePhotoLibrary(photos: threeSimilar());
    await tester.pumpWidget(keepbestApp(library));
    await scanLibrary(tester);

    await tester.tap(find.byTooltip(Strings.deleteGroupButton(2)));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsNothing);
    expect(library.trashRequests, [
      ['1', '2'],
    ]);
    expect(find.byType(PhotoTile), findsNothing);
    expect(find.text(Strings.noGroupsLeft), findsOneWidget);
  });

  testWidgets('xóa hết: phải qua cảnh báo rồi mới tới hộp thoại hệ thống', (
    tester,
  ) async {
    usePhoneScreen(tester);
    final library = FakePhotoLibrary(photos: threeSimilar());
    await tester.pumpWidget(keepbestApp(library));
    await scanLibrary(tester);
    await tester.tap(find.byTooltip(Strings.selectAll));
    await tester.pumpAndSettle();
    expect(find.text(Strings.nothingKept), findsOneWidget);

    await tester.tap(find.byTooltip(Strings.deleteGroupButton(3)));
    await tester.pumpAndSettle();
    expect(find.text(Strings.deleteAllWarning(1, 3, 0)), findsOneWidget);
    await tester.tap(find.text(Strings.cancel));
    await tester.pumpAndSettle();
    expect(library.trashRequests, isEmpty);
    expect(find.byType(PhotoTile), findsNWidgets(3));

    await tester.tap(find.byTooltip(Strings.deleteGroupButton(3)));
    await tester.pumpAndSettle();
    await tester.tap(find.text(Strings.deleteAllConfirm));
    await tester.pumpAndSettle();
    expect(library.trashRequests.single, hasLength(3));

    await tester.tap(find.byTooltip(Strings.resolvedTitle));
    await tester.pumpAndSettle();
    expect(find.text(Strings.resolvedSummary(0, 3)), findsOneWidget);
    expect(find.text(Strings.restore), findsNothing);
  });

  testWidgets('nút xóa mọi nhóm ở cuối danh sách cũng phải cảnh báo', (
    tester,
  ) async {
    usePhoneScreen(tester);
    final library = FakePhotoLibrary(
      photos: [
        ...threeSimilar(),
        for (var i = 0; i < 2; i++)
          PhotoInfo(
            id: 'b$i',
            takenAt: DateTime(2025, 1, 1, 0, 0, 10 - i),
            width: 300 + i,
            height: 100,
          ),
      ],
    );
    await tester.pumpWidget(keepbestApp(library));
    await scanLibrary(tester);
    await tester.tap(find.byTooltip(Strings.selectAll).first);
    await tester.pumpAndSettle();

    final deleteAll = find.text(Strings.deleteButton(4, 4 << 20));
    await tester.scrollUntilVisible(
      deleteAll,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(deleteAll);
    await tester.pumpAndSettle();
    expect(find.text(Strings.deleteAllWarning(1, 3, 0)), findsOneWidget);
    expect(library.trashRequests, isEmpty);
    await tester.tap(find.text(Strings.deleteAllConfirm));
    await tester.pumpAndSettle();
    expect(library.trashRequests.single, hasLength(4));
  });

  testWidgets('chạm dải ảnh nhỏ để chuyển ảnh đang xem', (tester) async {
    usePhoneScreen(tester);
    await tester.pumpWidget(
      keepbestApp(FakePhotoLibrary(photos: threeSimilar())),
    );
    await scanLibrary(tester);
    await tester.tap(
      find.descendant(of: tile(0), matching: find.byIcon(Icons.open_in_full)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel(RegExp('3/3\n')));
    await tester.pumpAndSettle();
    expect(find.text('3/3'), findsOneWidget);
    expect(find.byTooltip(Strings.markedDelete), findsOneWidget);
  });

  testWidgets('iPhone có tai thỏ: không tràn, nút không bị thanh Home che', (
    tester,
  ) async {
    const insets = FakeViewPadding(top: 59, bottom: 34);
    tester.view
      ..physicalSize = const Size(393, 852)
      ..devicePixelRatio = 1
      ..padding = insets
      ..viewPadding = insets;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      keepbestApp(FakePhotoLibrary(photos: threeSimilar())),
    );
    await scanLibrary(tester);
    expect(tester.getTopLeft(find.text(Strings.appName)).dy, greaterThan(59));

    await tester.tap(find.byTooltip(Strings.thresholdTitle));
    await tester.pumpAndSettle();
    expect(
      tester.getBottomLeft(find.text(Strings.loose)).dy,
      lessThanOrEqualTo(852 - 34),
    );
    await tester.tapAt(const Offset(200, 80));
    await tester.pumpAndSettle();

    await tester.tap(
      find.descendant(of: tile(0), matching: find.byIcon(Icons.open_in_full)),
    );
    await tester.pumpAndSettle();
    expect(
      tester.getBottomLeft(find.byType(GroupPhotoActions)).dy,
      lessThanOrEqualTo(852 - 34),
    );
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(PhotoViewerPage), findsNothing);
    expect(tester.takeException(), isNull);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('giữ tất cả rồi đưa lại từ màn hình Đã xử lý', (tester) async {
    usePhoneScreen(tester);
    await tester.pumpWidget(
      keepbestApp(FakePhotoLibrary(photos: threeSimilar())),
    );
    await scanLibrary(tester);
    await tester.tap(find.byTooltip(Strings.keepAll));
    await tester.pumpAndSettle();
    expect(find.byType(PhotoTile), findsNothing);

    await tester.tap(find.byTooltip(Strings.resolvedTitle));
    await tester.pumpAndSettle();
    expect(find.text(Strings.resolvedSummary(3, 0)), findsOneWidget);

    await tester.tap(find.text(Strings.restore));
    // Gom nhóm lại chạy trong isolate thật.
    for (var i = 0; i < 100; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
      if (find.text(Strings.restored).evaluate().isNotEmpty) break;
    }
    expect(find.text(Strings.resolvedEmpty), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(PhotoTile), findsNWidgets(3));
  });

  testWidgets('tấm nên giữ là ảnh lớn, chọn giữ hay xóa cũng không đổi chỗ', (
    tester,
  ) async {
    usePhoneScreen(tester);
    await tester.pumpWidget(
      keepbestApp(FakePhotoLibrary(photos: threeSimilar())),
    );
    await scanLibrary(tester);
    List<Rect> places() => [
      for (var i = 0; i < 3; i++) tester.getRect(tile(i)),
    ];
    final before = places();
    expect(before[0].width, greaterThan(before[1].width * 1.5));
    expect(before[0].width / before[0].height, closeTo(2, 0.01));
    expect(find.text(Strings.suggested), findsOneWidget);

    await tester.tap(tile(0));
    await tester.tap(tile(1));
    await tester.pumpAndSettle();
    expect(places(), before);
  });

  testWidgets('ảnh linh tinh: ảnh ngang và dọc giữ đúng tỉ lệ', (tester) async {
    usePhoneScreen(tester);
    final photos = [
      for (final (i, (width, height)) in const [
        (4000, 3000),
        (3000, 4000),
        (1080, 1920),
        (3024, 4032),
      ].indexed)
        PhotoInfo(
          id: 's$i',
          takenAt: DateTime(2026, 1, 10 - i),
          width: width,
          height: height,
          isScreenshot: true,
        ),
    ];
    await tester.pumpWidget(keepbestApp(FakePhotoLibrary(photos: photos)));
    await scanLibrary(tester);
    await tester.tap(find.text(Strings.junkTitle));
    await tester.pumpAndSettle();
    await tester.tap(find.text(Strings.screenshots));
    await tester.pumpAndSettle();

    for (final (i, photo) in photos.indexed) {
      final size = tester.getSize(find.byType(SelectablePhotoTile).at(i));
      expect(size.aspectRatio, closeTo(photo.width / photo.height, 0.01));
    }
  });

  testWidgets(
    'ảnh linh tinh: không chọn sẵn, chọn rồi hủy xóa, giữ lại, bỏ giữ',
    (tester) async {
      usePhoneScreen(tester);
      final library = FakePhotoLibrary(photos: singles(), userConfirms: false);
      await tester.pumpWidget(keepbestApp(library));
      await scanLibrary(tester);
      expect(find.text(Strings.photosAndSize(3, 3 << 20)), findsOneWidget);

      await tester.tap(find.text(Strings.junkTitle));
      await tester.pumpAndSettle();
      expect(find.text(Strings.photosAndSize(2, 2 << 20)), findsOneWidget);
      expect(find.text(Strings.photosAndSize(1, 1 << 20)), findsOneWidget);
      expect(find.text(Strings.photosAndSize(0, 0)), findsOneWidget);

      await tester.tap(find.text(Strings.screenshots));
      await tester.pumpAndSettle();
      expect(find.byType(SelectablePhotoTile), findsNWidgets(2));
      expect(find.text(Strings.noneSelected), findsOneWidget);
      await tester.tap(find.text(Strings.delete));
      await tester.pumpAndSettle();
      expect(library.trashRequests, isEmpty);

      // Chọn trong màn hình xem lớn, rồi chọn tất cả.
      await tester.tap(find.byIcon(Icons.open_in_full).first);
      await tester.pumpAndSettle();
      expect(find.byType(PhotoViewerPage), findsOneWidget);
      await tester.tap(find.byTooltip(Strings.select));
      await tester.pumpAndSettle();
      expect(find.byTooltip(Strings.selected), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text(Strings.selectedSummary(1, 1 << 20)), findsOneWidget);
      await tester.tap(find.text(Strings.selectAllPhotos));
      await tester.pumpAndSettle();

      // Hủy ở hộp thoại hệ thống thì lựa chọn còn nguyên.
      await tester.tap(find.text(Strings.delete));
      await tester.pumpAndSettle();
      expect(library.trashRequests.single, ['s1', 's2']);
      expect(find.text(Strings.selectedSummary(2, 2 << 20)), findsOneWidget);

      await tester.tap(find.text(Strings.keepSelected));
      await tester.pumpAndSettle();
      expect(find.text(Strings.junkEmpty), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip(Strings.resolvedTitle));
      await tester.pumpAndSettle();
      await tester.tap(find.text(Strings.keptSinglesTitle));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(SelectablePhotoTile).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text(Strings.forgetKept(1)));
      // Gom nhóm lại chạy trong isolate thật.
      for (var i = 0; i < 100; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
        if (find.text(Strings.forgetKept(0)).evaluate().isNotEmpty) break;
      }
      await tester.pumpAndSettle();
      expect(find.text(Strings.forgotKept), findsOneWidget);
      expect(find.byType(SelectablePhotoTile), findsOneWidget);
    },
  );

  testWidgets('ảnh linh tinh: màn hình hẹp, chữ to không tràn', (tester) async {
    tester.view
      ..physicalSize = const Size(320, 640)
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(keepbestApp(FakePhotoLibrary(photos: singles())));
    await scanLibrary(tester);
    await tester.tap(find.text(Strings.junkTitle));
    await tester.pumpAndSettle();
    await tester.tap(find.text(Strings.screenshots));
    await tester.pumpAndSettle();
    await tester.tap(find.text(Strings.selectAllPhotos));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('màn hình hẹp, chữ to: đủ nhãn mà không tràn', (tester) async {
    tester.view
      ..physicalSize = const Size(320, 640)
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final store = FakeResolvedStore();
    await store.add([
      const GroupResolution(keptIds: {'0'}),
    ]);
    await tester.pumpWidget(
      KeepbestApp(
        library: FakePhotoLibrary(photos: threeSimilar()),
        cache: FakeAnalysisCache(),
        resolvedStore: store,
        videoLibrary: FakeVideoLibrary(),
        videoCache: FakeVideoCache(),
        keptVideoStore: FakeKeptVideoStore(),
      ),
    );
    await scanLibrary(tester);

    expect(tester.takeException(), isNull);
    // Màn hình hẹp nên phần đầu trang cao, phải cuộn mới tới ảnh.
    await tester.scrollUntilVisible(
      find.byIcon(Icons.bookmark),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    expect(tester.takeException(), isNull);
    expect(find.byIcon(Icons.bookmark), findsOneWidget);
    expect(find.byIcon(Icons.fiber_new), findsNWidgets(2));
  });
}
