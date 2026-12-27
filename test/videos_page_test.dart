import 'package:flutter_test/flutter_test.dart';
import 'package:keepbest/core/videos/video_info.dart';
import 'package:keepbest/data/photo_library.dart';
import 'package:keepbest/features/videos/video_preview_page.dart';
import 'package:keepbest/features/videos/video_tile.dart';
import 'package:keepbest/main.dart';
import 'package:keepbest/ui/strings.dart';
import 'package:material_ui/material_ui.dart';

import 'fake_photo_library.dart';
import 'fake_video_library.dart';

const _mb = 1024 * 1024;

FakeVideoLibrary videoLibrary() => FakeVideoLibrary(
  videos: [
    for (final id in ['a', 'b', 'cloud'])
      VideoInfo(
        id: id,
        takenAt: DateTime(2026, 1, 2),
        duration: const Duration(seconds: 75),
        modifiedAt: 1,
        isLocal: id != 'cloud',
      ),
  ],
  sizes: {'a': 700 * _mb, 'b': 700 * _mb},
  contents: {'a': 'x', 'b': 'x'},
);

Future<void> openVideos(WidgetTester tester, FakeVideoLibrary library) async {
  await tester.pumpWidget(
    KeepbestApp(
      library: FakePhotoLibrary(),
      cache: FakeAnalysisCache(),
      resolvedStore: FakeResolvedStore(),
      videoLibrary: library,
      videoCache: FakeVideoCache(),
      keptVideoStore: FakeKeptVideoStore(),
    ),
  );
  await tester.tap(find.text(Strings.openVideos));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('hiện thông tin clip, xem trước, chọn, cảnh báo rồi mới xóa', (
    tester,
  ) async {
    final library = videoLibrary();
    await openVideos(tester, library);
    expect(find.byType(VideoTile), findsNWidgets(3));
    expect(find.text('700,0 MB'), findsNWidgets(2));
    expect(find.textContaining('1:15 · 02/01/2026'), findsNWidgets(3));
    expect(find.textContaining(Strings.videoInCloud), findsOneWidget);
    expect(find.textContaining(Strings.videosTrashNote), findsOneWidget);
    expect(find.text(Strings.noVideoSelected), findsOneWidget);

    await tester.tap(find.text('700,0 MB').first);
    await tester.pumpAndSettle();
    expect(find.byType(VideoPreviewPage), findsOneWidget);
    expect(find.text(Strings.videoPlayFailed), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text(Strings.videosDuplicate));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Checkbox).at(0));
    await tester.pumpAndSettle();
    expect(find.text(Strings.allCopiesSelected), findsNothing);
    await tester.tap(find.byType(Checkbox).at(1));
    await tester.pumpAndSettle();
    expect(find.text(Strings.allCopiesSelected), findsOneWidget);
    expect(find.text('Đã chọn 2 clip · 1,37 GB'), findsOneWidget);

    await tester.tap(find.text(Strings.delete));
    await tester.pumpAndSettle();
    expect(find.text(Strings.deleteCopiesWarning(1, 0)), findsOneWidget);
    await tester.tap(find.text(Strings.cancel));
    await tester.pumpAndSettle();
    expect(library.trashRequests, isEmpty);

    // Còn giữ một bản thì không cảnh báo, sang thẳng hộp thoại hệ thống.
    await tester.tap(find.byType(Checkbox).at(1));
    await tester.pumpAndSettle();
    await tester.tap(find.text(Strings.delete));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(library.trashRequests.single, hasLength(1));
    expect(find.text(Strings.videosDeleted(1, 700 * _mb)), findsOneWidget);
  });

  testWidgets('từ chối quyền clip thì phần ảnh vẫn quét được', (tester) async {
    await openVideos(tester, FakeVideoLibrary(access: PhotoAccess.denied));
    expect(find.text(Strings.videosDenied), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text(Strings.scan));
    for (var i = 0; i < 100; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
      if (find.text(Strings.noGroups).evaluate().isNotEmpty) break;
    }
    expect(find.text(Strings.noGroups), findsOneWidget);
    expect(find.text(Strings.videosEntryHint), findsOneWidget);
  });

  testWidgets('màn hình hẹp, chữ to không tràn', (tester) async {
    tester.view
      ..physicalSize = const Size(320, 640)
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await openVideos(tester, videoLibrary());
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text(Strings.videosDuplicate));
    await tester.pumpAndSettle();
    await tester.tap(find.text(Strings.videosDuplicate));
    await tester.pumpAndSettle();
    expect(find.byType(Card), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
