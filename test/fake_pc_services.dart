import 'package:keepbest/core/transfer/pc_share.dart';
import 'package:keepbest/data/pc_share_store.dart';
import 'package:keepbest/data/pc_transfer.dart';
import 'package:keepbest/data/transfer_device.dart';

/// PC giả. Chép được mọi file, trừ những file có trong [errors].
class FakePcTransfer implements PcTransfer {
  Map<String, TransferError> errors = {};
  TransferError? checkError;

  /// Chờ người dùng bấm dừng trước khi chép.
  bool waitForStop = false;

  final List<PcShare> checked = [];
  final List<List<String>> sent = [];

  @override
  Future<void> check(PcShare share) async {
    checked.add(share);
    if (checkError case final error?) throw TransferException(error);
  }

  @override
  Stream<TransferEvent> send(
    PcShare share,
    List<String> paths, {
    required Future<void> cancelled,
  }) async* {
    sent.add(paths);
    for (final (index, path) in paths.indexed) {
      yield TransferProgress(index, verifying: false, done: 1, total: 2);
      if (waitForStop) {
        await cancelled;
        return;
      }
      final error = errors[path];
      if (error == null) {
        yield ClipCopied(index);
      } else if (error.stopsEverything) {
        throw TransferException(error);
      } else {
        yield ClipFailed(index, error);
      }
    }
  }
}

class FakePcShareStore implements PcShareStore {
  PcShare? saved;

  @override
  Future<PcShare?> load() async => saved;

  @override
  Future<void> save(PcShare share) async => saved = share;
}

class FakeTransferDevice implements TransferDevice {
  bool allowsLocation = true;
  bool screenOn = false;

  @override
  Future<bool> requestMediaLocation() async => allowsLocation;

  @override
  Future<void> keepScreenOn(bool on) async => screenOn = on;
}
