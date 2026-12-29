import 'package:flutter_test/flutter_test.dart';
import 'package:keepbest/core/transfer/pc_share.dart';
import 'package:keepbest/core/videos/video_info.dart';
import 'package:keepbest/data/pc_transfer.dart';
import 'package:keepbest/features/transfer/pc_settings_page.dart';
import 'package:keepbest/features/transfer/transfer_page.dart';
import 'package:keepbest/features/videos/videos_page.dart';
import 'package:keepbest/ui/strings.dart';
import 'package:material_ui/material_ui.dart';

import 'fake_pc_services.dart';
import 'fake_video_library.dart';

const _mb = 1024 * 1024;
const _share = PcShare(
  host: '192.168.1.10',
  share: 'Clip',
  user: 'dienthoai',
  password: 'mk',
  folder: 'android',
);

void main() {
  late FakeVideoLibrary library;
  late FakePcTransfer transfer;
  late FakePcShareStore store;
  late FakeTransferDevice device;

  setUp(() {
    library = FakeVideoLibrary(
      videos: [
        for (final id in ['a', 'b', 'cloud'])
          VideoInfo(id: id, takenAt: DateTime(2026), isLocal: id != 'cloud'),
      ],
      sizes: {'a': 300 * _mb, 'b': 200 * _mb},
    )..paths = {'a': '/a.mp4', 'b': '/b.mp4'};
    transfer = FakePcTransfer();
    store = FakePcShareStore()..saved = _share;
    device = FakeTransferDevice();
  });

  /// Mở phần Clip, chọn [count] clip đầu rồi bấm chuyển sang PC.
  Future<void> sendFirst(WidgetTester tester, int count) async {
    await tester.pumpWidget(
      MaterialApp(
        home: VideosPage(
          library: library,
          cache: FakeVideoCache(),
          keptStore: FakeKeptVideoStore(),
          pcServices: (transfer: transfer, store: store, device: device),
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (var i = 0; i < count; i++) {
      await tester.tap(find.byType(Checkbox).at(i));
    }
    await tester.pump();
    await tester.tap(find.text(Strings.sendToPc));
  }

  testWidgets('chép xong không tự xóa, bấm xóa thì hệ thống hỏi lại', (
    tester,
  ) async {
    await sendFirst(tester, 2);
    await tester.pumpAndSettle();
    expect(transfer.sent.single, ['/a.mp4', '/b.mp4']);
    expect(find.text(Strings.transferDone(2, 500 * _mb)), findsOneWidget);
    expect(find.text(Strings.transferOnlyCopy), findsOneWidget);
    expect(find.text(Strings.transferLostLocation), findsNothing);
    expect(library.trashRequests, isEmpty);
    expect(device.screenOn, isFalse);

    await tester.tap(find.text(Strings.deleteCopied(2)));
    await tester.pumpAndSettle();
    expect(library.trashRequests, [
      ['a', 'b'],
    ]);
    expect(find.text(Strings.videosDeleted(2, 500 * _mb)), findsOneWidget);
  });

  testWidgets('chỉ đề nghị xóa clip đã khớp, bấm "Chưa xóa" thì giữ hết', (
    tester,
  ) async {
    transfer.errors = {'/a.mp4': TransferError.mismatch};
    device.allowsLocation = false;
    await sendFirst(tester, 3);
    await tester.pumpAndSettle();
    expect(find.text(Strings.transferDone(1, 200 * _mb)), findsOneWidget);
    expect(find.text(Strings.transferNotCopied(2)), findsOneWidget);
    expect(find.text(Strings.transferMismatch), findsOneWidget);
    expect(find.text(Strings.transferUnreadable), findsOneWidget);
    expect(find.text(Strings.transferLostLocation), findsOneWidget);

    await tester.ensureVisible(find.text(Strings.keepOnPhone));
    await tester.tap(find.text(Strings.keepOnPhone));
    await tester.pumpAndSettle();
    expect(library.trashRequests, isEmpty);

    await tester.tap(find.text(Strings.sendToPc));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text(Strings.deleteCopied(1)));
    await tester.tap(find.text(Strings.deleteCopied(1)));
    await tester.pumpAndSettle();
    expect(library.trashRequests, [
      ['b'],
    ]);
  });

  testWidgets('PC tắt thì báo lỗi, không có nút xóa, thử lại được', (
    tester,
  ) async {
    transfer.errors = {'/a.mp4': TransferError.unreachable};
    await sendFirst(tester, 2);
    await tester.pumpAndSettle();
    expect(find.text(Strings.pcUnreachable), findsOneWidget);
    expect(find.byIcon(Icons.delete_outline), findsNothing);

    transfer.errors = {};
    await tester.tap(find.text(Strings.retry));
    await tester.pumpAndSettle();
    expect(find.text(Strings.deleteCopied(2)), findsOneWidget);
  });

  testWidgets('đang chép mà bấm quay lại thì dừng chứ không thoát ngay', (
    tester,
  ) async {
    transfer.waitForStop = true;
    await sendFirst(tester, 1);
    // Thanh tiến độ chạy mãi nên không dùng pumpAndSettle được.
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text(Strings.transferClip(1, 1)), findsOneWidget);
    expect(device.screenOn, isTrue);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(TransferPage), findsOneWidget);
    expect(find.text(Strings.transferNotCopied(1)), findsOneWidget);
    expect(device.screenOn, isFalse);
  });

  testWidgets('lần đầu phải nhập thông tin PC, sai thì không lưu', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(320, 1000)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    store.saved = null;
    transfer.checkError = TransferError.wrongPassword;
    await sendFirst(tester, 1);
    await tester.pumpAndSettle();
    expect(find.byType(PcSettingsPage), findsOneWidget);

    await tester.tap(find.text(Strings.pcCheckAndSave));
    await tester.pumpAndSettle();
    expect(find.text(Strings.fieldRequired), findsNWidgets(4));
    expect(transfer.checked, isEmpty);

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), r'\\192.168.1.10\Clip\android');
    await tester.enterText(fields.at(3), 'dienthoai');
    await tester.enterText(fields.at(4), 'mk');
    await tester.tap(find.text(Strings.pcCheckAndSave));
    await tester.pumpAndSettle();
    expect(find.text(Strings.pcWrongPassword), findsOneWidget);
    expect(store.saved, isNull);

    transfer.checkError = null;
    await tester.tap(find.text(Strings.pcCheckAndSave));
    await tester.pumpAndSettle();
    expect(store.saved?.toJson(), _share.toJson());
    expect(transfer.sent, hasLength(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('đổi mỗi địa chỉ PC, các ô khác đã điền sẵn', (tester) async {
    transfer.errors = {'/a.mp4': TransferError.nameNotFound};
    await sendFirst(tester, 1);
    await tester.pumpAndSettle();
    expect(find.text(Strings.pcNameNotFound), findsOneWidget);
    transfer.errors = {};
    await tester.tap(find.text(Strings.editPcSettings));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'DESKTOP-ABC');
    await tester.tap(find.text(Strings.pcCheckAndSave));
    await tester.pumpAndSettle();
    expect(store.saved?.toJson(), {..._share.toJson(), 'host': 'DESKTOP-ABC'});
    expect(find.text(Strings.deleteCopied(1)), findsOneWidget);
  });
}
