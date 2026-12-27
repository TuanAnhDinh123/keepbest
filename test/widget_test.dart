import 'package:flutter_test/flutter_test.dart';
import 'package:keepbest/core/grouping/resolved_group.dart';
import 'package:keepbest/core/photo_info.dart';
import 'package:keepbest/data/photo_library.dart';
import 'package:keepbest/features/duplicates/photo_tile.dart';
import 'package:keepbest/features/duplicates/photo_viewer_page.dart';
import 'package:keepbest/main.dart';
import 'package:keepbest/ui/strings.dart';
import 'package:material_ui/material_ui.dart';

import 'fake_photo_library.dart';

Widget keepbestApp(FakePhotoLibrary library) => KeepbestApp(
  library: library,
  cache: FakeAnalysisCache(),
  resolvedStore: FakeResolvedStore(),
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

Future<void> scanLibrary(WidgetTester tester) async {
  await tester.tap(find.text(Strings.scan));
  await tester.pump();
  await waitForScan(tester);
}

Future<void> waitForScan(WidgetTester tester) async {
  // Dấu vân tay được tính trong isolate thật, phải chờ bằng thời gian thật.
  for (var i = 0; i < 100; i++) {
    if (find.byType(LinearProgressIndicator).evaluate().isEmpty) break;
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

Finder tile(int index) => find.byType(PhotoTile).at(index);

void main() {
  testWidgets('bị từ chối quyền thì hiện hướng dẫn mở Cài đặt', (tester) async {
    await tester.pumpWidget(
      keepbestApp(FakePhotoLibrary(access: PhotoAccess.denied)),
    );
    expect(find.text(Strings.scan), findsOneWidget);

    await scanLibrary(tester);

    expect(find.text(Strings.accessDenied), findsOneWidget);
    expect(find.text(Strings.openSettings), findsOneWidget);
  });

  testWidgets('không có ảnh giống nhau thì không hiện nút xóa', (tester) async {
    await tester.pumpWidget(keepbestApp(FakePhotoLibrary()));
    await scanLibrary(tester);

    expect(find.text(Strings.noGroups), findsOneWidget);
    expect(find.text(Strings.nothingSelected), findsNothing);
  });

  testWidgets('bấm Quét là quét ngay, có tiến độ và nút dừng', (tester) async {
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
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });

  testWidgets('chạm ảnh để đổi giữ/xóa, chạm kính lúp để xem lớn', (
    tester,
  ) async {
    await tester.pumpWidget(
      keepbestApp(FakePhotoLibrary(photos: threeSimilar())),
    );
    await scanLibrary(tester);
    expect(find.text(Strings.deleteGroupButton(2)), findsOneWidget);

    await tester.tap(tile(1));
    await tester.pumpAndSettle();
    expect(find.byType(PhotoViewerPage), findsNothing);
    expect(find.text(Strings.deleteGroupButton(1)), findsOneWidget);

    await tester.tap(
      find.descendant(of: tile(2), matching: find.byIcon(Icons.zoom_in)),
    );
    await tester.pumpAndSettle();
    expect(find.byType(PhotoViewerPage), findsOneWidget);
    expect(find.text('3/3'), findsOneWidget);
  });

  testWidgets('chọn trong màn hình xem đồng bộ với danh sách nhóm', (
    tester,
  ) async {
    await tester.pumpWidget(
      keepbestApp(FakePhotoLibrary(photos: threeSimilar())),
    );
    await scanLibrary(tester);
    await tester.tap(
      find.descendant(of: tile(0), matching: find.byIcon(Icons.zoom_in)),
    );
    await tester.pumpAndSettle();

    // Tấm được đề xuất giữ cũng chọn xóa được.
    expect(find.text(Strings.keeping), findsOneWidget);
    await tester.tap(find.text(Strings.markDelete));
    await tester.pumpAndSettle();
    expect(find.text(Strings.markedDelete), findsOneWidget);

    await tester.fling(find.byType(PageView), const Offset(-400, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.text('2/3'), findsOneWidget);
    await tester.tap(find.text(Strings.keepThis));
    await tester.pumpAndSettle();
    expect(find.text(Strings.keeping), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    final tiles = tester.widgetList<PhotoTile>(find.byType(PhotoTile));
    expect([for (final t in tiles) t.isSelected], [true, false, true]);
    expect([for (final t in tiles) t.isSuggested], [true, false, false]);
  });

  testWidgets('xóa xong thì nhóm rời danh sách, không cảnh báo xóa hết', (
    tester,
  ) async {
    final library = FakePhotoLibrary(photos: threeSimilar());
    await tester.pumpWidget(keepbestApp(library));
    await scanLibrary(tester);

    await tester.tap(find.text(Strings.deleteGroupButton(2)));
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
    final library = FakePhotoLibrary(photos: threeSimilar());
    await tester.pumpWidget(keepbestApp(library));
    await scanLibrary(tester);
    await tester.tap(find.text(Strings.selectAll));
    await tester.pumpAndSettle();
    expect(find.text(Strings.nothingKept), findsOneWidget);

    await tester.tap(find.text(Strings.deleteGroupButton(3)));
    await tester.pumpAndSettle();
    expect(find.text(Strings.deleteAllWarning(1, 3, 0)), findsOneWidget);
    await tester.tap(find.text(Strings.cancel));
    await tester.pumpAndSettle();
    expect(library.trashRequests, isEmpty);
    expect(find.byType(PhotoTile), findsNWidgets(3));

    // Nút xóa chung ở cuối màn hình cũng phải cảnh báo.
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(library.trashRequests, isEmpty);
    await tester.tap(find.text(Strings.deleteAllConfirm));
    await tester.pumpAndSettle();
    expect(library.trashRequests.single, hasLength(3));

    await tester.tap(find.byTooltip(Strings.resolvedTitle));
    await tester.pumpAndSettle();
    expect(find.text(Strings.resolvedSummary(0, 3)), findsOneWidget);
    expect(find.text(Strings.restore), findsNothing);
  });

  testWidgets('giữ tất cả rồi đưa lại từ màn hình Đã xử lý', (tester) async {
    await tester.pumpWidget(
      keepbestApp(FakePhotoLibrary(photos: threeSimilar())),
    );
    await scanLibrary(tester);
    await tester.tap(find.text(Strings.keepAll));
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
      ),
    );
    await scanLibrary(tester);

    expect(tester.takeException(), isNull);
    expect(find.text(Strings.keptBefore), findsOneWidget);
    expect(find.text(Strings.newPhoto), findsNWidgets(2));
  });
}
