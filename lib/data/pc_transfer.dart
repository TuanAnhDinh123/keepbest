import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:dart_smb2/dart_smb2.dart';
import 'package:keepbest/core/transfer/pc_share.dart';
import 'package:keepbest/data/pc_finder.dart';

enum TransferError {
  unreachable,

  /// Không tìm thấy máy nào có tên này trong mạng.
  nameNotFound,
  wrongPassword,
  shareNotFound,
  noPermission,
  diskFull,

  /// Bản trên PC không giống clip gốc.
  mismatch,

  /// Không đọc được clip trên điện thoại.
  unreadable,
  other;

  /// Lỗi của kết nối hoặc của PC, clip nào cũng sẽ gặp nên phải dừng cả lượt.
  bool get stopsEverything => switch (this) {
    mismatch || unreadable || other => false,
    _ => true,
  };
}

class TransferException implements Exception {
  const TransferException(this.error, [this.detail = '']);

  final TransferError error;
  final String detail;

  @override
  String toString() => 'TransferException(${error.name}) $detail';
}

/// Diễn biến của một lượt chép. [index] là vị trí trong danh sách gửi vào.
sealed class TransferEvent {
  const TransferEvent(this.index);

  final int index;
}

class TransferProgress extends TransferEvent {
  const TransferProgress(
    super.index, {
    required this.verifying,
    required this.done,
    required this.total,
  });

  /// Đang đọc lại bản trên PC để so với clip gốc.
  final bool verifying;
  final int done;
  final int total;
}

/// Trên PC đã có bản giống clip gốc từng byte.
class ClipCopied extends TransferEvent {
  const ClipCopied(super.index);
}

class ClipFailed extends TransferEvent {
  const ClipFailed(super.index, this.error);

  final TransferError error;
}

/// Chép clip sang thư mục share trên PC. Không bao giờ đụng tới clip gốc, cũng
/// không ghi đè file nào đã có trên PC.
abstract interface class PcTransfer {
  /// Thử đăng nhập và ghi một file nhỏ rồi xóa đi.
  /// Lỗi thì ném [TransferException].
  Future<void> check(PcShare share);

  /// Chép lần lượt các file ở [paths], đọc lại từng bản để so với clip gốc.
  /// Lỗi khiến cả lượt phải dừng được báo bằng [TransferException].
  /// [cancelled] hoàn thành thì ngừng, clip đang chép dở bị bỏ.
  Stream<TransferEvent> send(
    PcShare share,
    List<String> paths, {
    required Future<void> cancelled,
  });
}

/// Dùng giao thức SMB, thứ Windows dùng cho thư mục share. Chỉ kết nối tới địa
/// chỉ người dùng đã nhập.
class SmbPcTransfer implements PcTransfer {
  @override
  Future<void> check(PcShare share) async {
    Smb2Pool? pool;
    try {
      pool = await _connect(share);
      await _openFolder(pool, share);
      final name = share.pathOf('.keepbest-${Random().nextInt(1 << 32)}.tmp');
      await pool.writeFile(name, Uint8List.fromList([1]));
      await pool.deleteFile(name);
    } on Smb2Exception catch (error) {
      throw _translate(error);
    } finally {
      await pool?.disconnect();
    }
  }

  @override
  Stream<TransferEvent> send(
    PcShare share,
    List<String> paths, {
    required Future<void> cancelled,
  }) async* {
    // So nội dung clip vài GB là việc nặng nên cả lượt chép chạy trong isolate
    // riêng. Isolate gửi cổng để ra lệnh ngừng, rồi các TransferEvent, cuối cùng
    // là `null`. Lỗi thì là TransferException, hoặc List nếu isolate bị hỏng.
    final port = ReceivePort();
    try {
      await Isolate.spawn(
        _sendInIsolate,
        (port.sendPort, share, paths),
        onError: port.sendPort,
        onExit: port.sendPort,
      );
      await for (final message in port) {
        switch (message) {
          case SendPort():
            unawaited(cancelled.then((_) => message.send(null)));
          case TransferEvent():
            yield message;
          case TransferException():
            throw message;
          case List():
            throw TransferException(TransferError.other, '${message.first}');
          default:
            return;
        }
      }
    } finally {
      port.close();
    }
  }
}

Future<Smb2Pool> _connect(PcShare share, [Smb2CancelToken? token]) async {
  // Tách cổng nếu có. Địa chỉ IPv6 có nhiều dấu hai chấm nên để nguyên.
  final (name, port) = switch (share.host.split(':')) {
    [final name, final port] => (name, ':$port'),
    _ => (share.host, ''),
  };
  final address = await findPc(name);
  token?.throwIfCancelled();
  if (address == null) {
    throw TransferException(TransferError.nameNotFound, name);
  }
  return Smb2Pool.connect(
    host: '$address$port',
    share: share.share,
    user: share.user,
    password: share.password,
    workers: 2,
    connectTimeout: const Duration(seconds: 10),
    // Để không ai trong mạng sửa được dữ liệu trên đường đi.
    signing: true,
    cancelToken: token,
  );
}

Future<void> _sendInIsolate((SendPort, PcShare, List<String>) request) async {
  final (port, share, paths) = request;
  final token = Smb2CancelToken();
  final stop = ReceivePort()..listen((_) => token.cancel());
  port.send(stop.sendPort);
  Smb2Pool? pool;
  TransferException? failure;
  try {
    pool = await _connect(share, token);
    await _openFolder(pool, share, token);
    for (final (index, path) in paths.indexed) {
      if (token.isCancelled) break;
      try {
        await _sendOne(pool, share, index, File(path), token, port);
        port.send(ClipCopied(index));
      } catch (error) {
        if (error is Smb2Exception && error.isCancelled) break;
        final translated = _translate(error);
        if (translated.error.stopsEverything) throw translated;
        port.send(ClipFailed(index, translated.error));
      }
    }
  } catch (error) {
    if (!(error is Smb2Exception && error.isCancelled)) {
      failure = _translate(error);
    }
  } finally {
    stop.close();
    await pool?.disconnect();
  }
  port.send(failure);
}

/// Tạo thư mục con nếu chưa có.
Future<void> _openFolder(
  Smb2Pool pool,
  PcShare share, [
  Smb2CancelToken? token,
]) async {
  if (share.folder.isEmpty) return;
  await pool.mkdir(share.folder, recursive: true, cancelToken: token);
}

Future<void> _sendOne(
  Smb2Pool pool,
  PcShare share,
  int index,
  File file,
  Smb2CancelToken token,
  SendPort port,
) async {
  final size = await file.length();
  void report(int done, {required bool verifying}) => port.send(
    TransferProgress(index, verifying: verifying, done: done, total: size),
  );
  Future<bool> matches(String name) => _sameContent(
    pool,
    name,
    file,
    size,
    token,
    (done) => report(done, verifying: true),
  );

  report(0, verifying: false);
  final original = windowsFileName(file.uri.pathSegments.last);
  // Tên đã có trên PC: nếu chính là clip này (lần trước chép xong mà chưa xóa)
  // thì thôi, nếu là file khác thì lấy tên mới.
  var name = share.pathOf(original);
  for (var copy = 1; await pool.exists(name, cancelToken: token); copy++) {
    if (await matches(name)) return;
    name = share.pathOf(numberedFileName(original, copy + 1));
  }

  await _removeLeftovers(pool, share, name, token);
  final space = await pool.statvfs('', cancelToken: token);
  if (space.availableBlocks * space.fragmentSize < size) {
    throw const TransferException(TransferError.diskFull);
  }
  final modified = await file.lastModified();
  await pool.uploadFile(
    file.path,
    name,
    overwrite: false,
    modified: modified.millisecondsSinceEpoch > 0 ? modified : null,
    onProgress: (sent, _) => report(sent, verifying: false),
    cancelToken: token,
  );
  if (!await matches(name)) {
    // Bản hỏng do chính lượt này vừa tạo ra, không để lại cho người dùng nhầm.
    await pool.deleteFile(name);
    throw const TransferException(TransferError.mismatch);
  }
}

/// Bỏ bản chép dở của chính [name] còn sót từ lần mất mạng trước. Thư viện đặt
/// tên bản dở là `<tên>.part-<mã>`. Không xóa được thì thôi, chỉ tốn chỗ.
Future<void> _removeLeftovers(
  Smb2Pool pool,
  PcShare share,
  String name,
  Smb2CancelToken token,
) async {
  final leftover = RegExp('^${RegExp.escape(name)}\\.part-[0-9a-f]{16}\$');
  for (final entry in await pool.listDirectory(
    share.folder,
    cancelToken: token,
  )) {
    final path = share.pathOf(entry.name);
    if (!leftover.hasMatch(path)) continue;
    try {
      await pool.deleteFile(path, cancelToken: token);
    } on Smb2Exception catch (error) {
      if (error.isCancelled || error.isNetworkFailure) rethrow;
    }
  }
}

/// Đọc lại [name] trên PC và so từng byte với [file].
Future<bool> _sameContent(
  Smb2Pool pool,
  String name,
  File file,
  int size,
  Smb2CancelToken token,
  void Function(int done) onProgress,
) async {
  final stat = await pool.stat(name, cancelToken: token);
  if (stat.type != Smb2FileType.file || stat.size != size) return false;
  final local = await file.open();
  var done = 0;
  try {
    await pool.readChunks(name, (remote) async {
      final mine = Uint8List(remote.length);
      var filled = 0;
      while (filled < mine.length) {
        final count = await local.readInto(mine, filled);
        if (count == 0) throw const _Different();
        filled += count;
      }
      for (var i = 0; i < mine.length; i++) {
        if (mine[i] != remote[i]) throw const _Different();
      }
      done += mine.length;
      onProgress(done);
    }, cancelToken: token);
    return done == size;
  } on _Different {
    return false;
  } finally {
    await local.close();
  }
}

class _Different implements Exception {
  const _Different();
}

TransferException _translate(Object error) {
  if (error is TransferException) return error;
  if (error is FileSystemException) {
    return TransferException(TransferError.unreadable, '$error');
  }
  if (error is! Smb2Exception) {
    return TransferException(TransferError.other, '$error');
  }
  // Lỗi đọc file trên điện thoại cũng được thư viện báo bằng Smb2Exception.
  if (error.cause is FileSystemException) {
    return TransferException(TransferError.unreadable, '$error');
  }
  return TransferException(switch (error.type) {
    Smb2ErrorType.connection ||
    Smb2ErrorType.timeout => TransferError.unreachable,
    Smb2ErrorType.auth => TransferError.wrongPassword,
    Smb2ErrorType.notFound => TransferError.shareNotFound,
    Smb2ErrorType.accessDenied => TransferError.noPermission,
    Smb2ErrorType.diskFull => TransferError.diskFull,
    _ => TransferError.other,
  }, '$error');
}
