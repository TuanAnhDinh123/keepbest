import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';

/// SHA-256 của toàn bộ file. File được đọc từng phần nhỏ trong isolate riêng nên
/// clip vài GB cũng không chiếm bộ nhớ và không làm giật giao diện.
///
/// [cancelled] hoàn thành thì ngừng đọc, đóng file rồi trả về `null`.
Future<String?> hashFile(String path, {Future<void>? cancelled}) async {
  final port = ReceivePort();
  await Isolate.spawn(
    _hashInIsolate,
    (port.sendPort, path),
    onError: port.sendPort,
    onExit: port.sendPort,
  );
  // Isolate gửi cổng để ra lệnh ngừng, rồi gửi hash, hoặc `null` nếu bị ngừng.
  // Lỗi thì được gửi dưới dạng List.
  await for (final message in port) {
    if (message is SendPort) {
      cancelled?.then((_) => message.send(null));
    } else if (message is List) {
      throw FileSystemException('${message.first}', path);
    } else {
      return message as String?;
    }
  }
  return null;
}

Future<void> _hashInIsolate((SendPort, String) request) async {
  final (port, path) = request;
  var stopped = false;
  final stop = ReceivePort()..listen((_) => stopped = true);
  port.send(stop.sendPort);
  try {
    Digest? digest;
    final hasher = sha256.startChunkedConversion(
      ChunkedConversionSink.withCallback((digests) => digest = digests.single),
    );
    await for (final chunk in File(path).openRead()) {
      if (stopped) break; // thoát vòng lặp cũng là đóng file
      hasher.add(chunk);
    }
    hasher.close();
    port.send(stopped ? null : digest.toString());
  } finally {
    stop.close();
  }
}
