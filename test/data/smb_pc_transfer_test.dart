import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:keepbest/core/transfer/pc_share.dart';
import 'package:keepbest/data/pc_transfer.dart';

/// Chép thật vào một máy chủ share, bỏ qua nếu không khai báo máy chủ:
///
///     KEEPBEST_SMB=may:cong/thu_muc KEEPBEST_SMB_USER=ten \
///     KEEPBEST_SMB_PASSWORD=mat_khau KEEPBEST_SMB_DIR=/duong/dan/tren/may \
///     flutter test test/data/smb_pc_transfer_test.dart
///
/// `KEEPBEST_SMB_DIR` là chính thư mục share đó, nhìn từ máy đang chạy test.
/// Mọi file trong đó sẽ bị xóa.
void main() {
  final env = Platform.environment;
  final address = parseShareAddress(env['KEEPBEST_SMB'] ?? '');
  PcShare share({
    String? name,
    String? password,
    String? host,
    String folder = '',
  }) => PcShare(
    folder: folder,
    host: host ?? address.host,
    share: name ?? address.share ?? '',
    user: env['KEEPBEST_SMB_USER'] ?? '',
    password: password ?? env['KEEPBEST_SMB_PASSWORD'] ?? '',
  );

  group('chép thật', skip: address.host.isEmpty, () {
    final transfer = SmbPcTransfer();
    final onPc = Directory(env['KEEPBEST_SMB_DIR'] ?? '.');
    late Directory phone;

    setUp(() {
      phone = Directory.systemTemp.createTempSync('keepbest_phone');
      for (final file in onPc.listSync()) {
        file.deleteSync(recursive: true);
      }
    });
    tearDown(() => phone.deleteSync(recursive: true));

    String clip(String name, int bytes, {int seed = 1}) {
      final random = Random(seed);
      final file = File('${phone.path}/$name')
        ..writeAsBytesSync([
          for (var i = 0; i < bytes; i++) random.nextInt(256),
        ])
        ..setLastModifiedSync(DateTime.utc(2025, 6, 1, 8));
      return file.path;
    }

    Future<List<TransferEvent>> send(List<String> paths) => transfer
        .send(share(), paths, cancelled: Completer<void>().future)
        .toList();

    List<String> namesOnPc() =>
        [for (final file in onPc.listSync()) file.uri.pathSegments.last]
          ..sort();

    test('kiểm tra kết nối, không để lại file', () async {
      await transfer.check(share());
      expect(onPc.listSync(), isEmpty);
    });

    test('báo đúng loại lỗi', () async {
      Matcher fails(TransferError error) => throwsA(
        isA<TransferException>().having((e) => e.error, 'error', error),
      );
      await expectLater(
        transfer.check(share(password: 'sai')),
        fails(TransferError.wrongPassword),
      );
      await expectLater(
        transfer.check(share(name: 'KhongCo')),
        fails(TransferError.shareNotFound),
      );
      await expectLater(
        transfer.check(share(host: '127.0.0.1:1')),
        fails(TransferError.unreachable),
      );
      await expectLater(
        transfer.send(share(password: 'sai'), [
          clip('a.mp4', 10),
        ], cancelled: Completer<void>().future).toList(),
        fails(TransferError.wrongPassword),
      );
    });

    test('chép giống hệt, giữ ngày, chép lại thì nhận ra', () async {
      final paths = [
        clip('Đà Lạt.mp4', 9 * 1024 * 1024 + 7),
        clip('nho.mp4', 10),
        clip('rong.mp4', 0),
      ];
      final events = await send(paths);
      expect(events.whereType<ClipCopied>().map((e) => e.index), [0, 1, 2]);
      expect(events.whereType<ClipFailed>(), isEmpty);
      for (final path in paths) {
        final copy = File('${onPc.path}/${Uri.file(path).pathSegments.last}');
        expect(copy.readAsBytesSync(), File(path).readAsBytesSync());
        expect(copy.lastModifiedSync().toUtc(), DateTime.utc(2025, 6, 1, 8));
      }

      final again = await send(paths);
      expect(again.whereType<ClipCopied>(), hasLength(3));
      expect(namesOnPc(), hasLength(3));
    });

    test('chép vào thư mục con, chưa có thì tạo', () async {
      final target = share(folder: 'dien thoai/android');
      await transfer.check(target);
      final path = clip('a.mp4', 10);
      for (var i = 0; i < 2; i++) {
        final events = await transfer.send(target, [
          path,
        ], cancelled: Completer<void>().future).toList();
        expect(events.whereType<ClipCopied>(), hasLength(1));
      }
      final copies = Directory('${onPc.path}/dien thoai/android').listSync();
      expect(
        (copies.single as File).readAsBytesSync(),
        File(path).readAsBytesSync(),
      );
    });

    test('trùng tên nhưng khác nội dung thì không ghi đè', () async {
      final old = File('${onPc.path}/a.mp4')..writeAsStringSync('0123456789');
      final path = clip('a.mp4', 10);
      final events = await send([path]);
      expect(events.whereType<ClipCopied>(), hasLength(1));
      expect(old.readAsStringSync(), '0123456789');
      expect(
        File('${onPc.path}/a (2).mp4').readAsBytesSync(),
        File(path).readAsBytesSync(),
      );
    });

    test('một clip không đọc được thì vẫn chép các clip khác', () async {
      final events = await send(['${phone.path}/mat.mp4', clip('a.mp4', 10)]);
      expect(
        events.whereType<ClipFailed>().single.error,
        TransferError.unreadable,
      );
      expect(events.whereType<ClipCopied>().single.index, 1);
    });

    test('dọn đúng bản dở của clip đó, không đụng file khác', () async {
      const others = ['a.mp4.part-nhac', 'b.mp4.part-0123456789abcdef'];
      for (final name in ['a.mp4.part-1a6b5754dbc75bf4', ...others]) {
        File('${onPc.path}/$name').writeAsStringSync('x');
      }
      await send([clip('a.mp4', 10)]);
      expect(namesOnPc(), ['a.mp4', ...others]);
    });

    test('bấm dừng thì không để lại bản dở', () async {
      final cancel = Completer<void>();
      final events = <TransferEvent>[];
      await for (final event in transfer.send(share(), [
        clip('a.mp4', 40 * 1024 * 1024),
      ], cancelled: cancel.future)) {
        events.add(event);
        if (!cancel.isCompleted) cancel.complete();
      }
      expect(events.whereType<ClipCopied>(), isEmpty);
      expect(namesOnPc(), isEmpty);
    });
  });
}
