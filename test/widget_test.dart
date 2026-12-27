import 'package:flutter_test/flutter_test.dart';
import 'package:keepbest/core/photo_info.dart';
import 'package:keepbest/data/photo_library.dart';
import 'package:keepbest/features/duplicates/duplicates_controller.dart';
import 'package:keepbest/features/duplicates/photo_tile.dart';
import 'package:keepbest/features/duplicates/photo_viewer_page.dart';
import 'package:keepbest/main.dart';
import 'package:keepbest/ui/strings.dart';
import 'package:material_ui/material_ui.dart';

import 'fake_photo_library.dart';

final recentOption = Strings.scanRecent(DuplicatesController.recentScanLimit);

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

Future<void> scanRecent(WidgetTester tester) async {
  await tester.tap(find.text(Strings.scan));
  await tester.pumpAndSettle();
  await tester.tap(find.text(recentOption));
  await tester.pump();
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
      KeepbestApp(library: FakePhotoLibrary(access: PhotoAccess.denied)),
    );
    expect(find.text(Strings.scan), findsOneWidget);

    await scanRecent(tester);

    expect(find.text(Strings.accessDenied), findsOneWidget);
    expect(find.text(Strings.openSettings), findsOneWidget);
  });

  testWidgets('không có ảnh giống nhau thì không hiện nút xóa', (tester) async {
    await tester.pumpWidget(KeepbestApp(library: FakePhotoLibrary()));
    await scanRecent(tester);

    expect(find.text(Strings.noGroups), findsOneWidget);
    expect(find.text(Strings.nothingSelected), findsNothing);
  });

  testWidgets('popup hỏi phạm vi quét, đóng popup thì không quét', (
    tester,
  ) async {
    final library = FakePhotoLibrary(photos: threeSimilar());
    await tester.pumpWidget(KeepbestApp(library: library));

    await tester.tap(find.text(Strings.scan));
    await tester.pumpAndSettle();
    expect(find.text(Strings.scanAll), findsOneWidget);
    expect(find.text('1.200 ảnh gần nhất'), findsOneWidget);

    await tester.tapAt(const Offset(5, 5)); // chạm ra ngoài popup
    await tester.pumpAndSettle();
    expect(find.text(Strings.scanAll), findsNothing);
    expect(find.text(Strings.intro), findsOneWidget);
    expect(library.loadLimits, isEmpty);

    await tester.tap(find.text(Strings.scan));
    await tester.pumpAndSettle();
    await tester.tap(find.text(Strings.scanAll));
    await tester.pumpAndSettle();
    expect(library.loadLimits, [null]);
  });

  testWidgets('ô tích ở góc dùng để chọn, chạm vào ảnh thì mở màn hình xem', (
    tester,
  ) async {
    await tester.pumpWidget(
      KeepbestApp(library: FakePhotoLibrary(photos: threeSimilar())),
    );
    await scanRecent(tester);
    expect(find.text(Strings.deleteGroupButton(2)), findsOneWidget);

    await tester.tap(
      find.descendant(of: tile(1), matching: find.byIcon(Icons.check_circle)),
    );
    await tester.pumpAndSettle();
    expect(find.byType(PhotoViewerPage), findsNothing);
    expect(find.text(Strings.deleteGroupButton(1)), findsOneWidget);

    await tester.tap(tile(2));
    await tester.pumpAndSettle();
    expect(find.byType(PhotoViewerPage), findsOneWidget);
    expect(find.text('3/3'), findsOneWidget);
  });

  testWidgets('chọn trong màn hình xem đồng bộ với danh sách nhóm', (
    tester,
  ) async {
    await tester.pumpWidget(
      KeepbestApp(library: FakePhotoLibrary(photos: threeSimilar())),
    );
    await scanRecent(tester);

    await tester.tap(tile(1));
    await tester.pumpAndSettle();
    expect(find.text('2/3'), findsOneWidget);
    expect(find.text(Strings.markedDelete), findsOneWidget);

    // Bỏ chọn xóa ảnh này.
    await tester.tap(find.text(Strings.markedDelete));
    await tester.pumpAndSettle();
    expect(find.text(Strings.markDelete), findsOneWidget);

    // Vuốt sang ảnh thứ ba và chọn làm tấm giữ.
    await tester.fling(find.byType(PageView), const Offset(-400, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.text('3/3'), findsOneWidget);
    await tester.tap(find.text(Strings.keepThis));
    await tester.pumpAndSettle();
    expect(find.text(Strings.keeping), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    // Ảnh 0 (tấm giữ cũ) được chọn xóa, ảnh 1 đã bỏ chọn, ảnh 2 là tấm giữ.
    expect(find.text(Strings.deleteGroupButton(1)), findsOneWidget);
    final tiles = tester.widgetList<PhotoTile>(find.byType(PhotoTile));
    expect([for (final t in tiles) t.isKeeper], [false, false, true]);
    expect([for (final t in tiles) t.isSelected], [true, false, false]);
  });

  testWidgets('nút xóa của nhóm xóa xong thì bỏ nhóm khỏi danh sách', (
    tester,
  ) async {
    final library = FakePhotoLibrary(photos: threeSimilar());
    await tester.pumpWidget(KeepbestApp(library: library));
    await scanRecent(tester);

    await tester.tap(find.text(Strings.deleteGroupButton(2)));
    await tester.pumpAndSettle();

    expect(library.trashRequests, [
      ['1', '2'],
    ]);
    expect(find.byType(PhotoTile), findsNothing);
    expect(find.text(Strings.noGroups), findsOneWidget);
  });
}
