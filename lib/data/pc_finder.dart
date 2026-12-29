import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:keepbest/core/transfer/name_query.dart';

/// Đổi tên máy (`DESKTOP-ABC`) thành địa chỉ IP trong mạng nhà, để IP của PC có
/// đổi thì vẫn tìm thấy. Địa chỉ IP thì giữ nguyên. Trả về `null` nếu không máy
/// nào nhận tên này.
///
/// Android cũ không tự tìm được tên máy Windows nên app tự hỏi trong mạng. Hỏi
/// mọi cách cùng lúc và lấy câu trả lời đầu tiên, vì tùy máy mà Windows chỉ trả
/// lời một vài cách.
Future<String?> findPc(
  String host, {
  Duration timeout = const Duration(seconds: 5),
}) async {
  if (InternetAddress.tryParse(host) != null || host.startsWith('[')) {
    return host;
  }
  final name = host.replaceFirst(
    RegExp(r'\.local\.?$', caseSensitive: false),
    '',
  );
  final found = Completer<String?>();
  void offer(Iterable<String> addresses) {
    for (final address in addresses) {
      // Bỏ địa chỉ trên Internet: có nhà mạng trả lời bừa cho tên không tồn tại.
      if (!found.isCompleted && isHomeAddress(address)) found.complete(address);
    }
  }

  Future<void> askSystem(String name) async {
    try {
      final addresses = await InternetAddress.lookup(
        name,
        type: InternetAddressType.IPv4,
      );
      offer(addresses.map((address) => address.address));
    } on SocketException {
      // Không biết tên này, còn các cách khác.
    }
  }

  unawaited(askSystem(host));
  RawDatagramSocket? socket;
  Timer? repeat;
  try {
    if (!name.contains('.')) {
      if (name == host) unawaited(askSystem('$name.local'));
      socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      final id = 1 + Random().nextInt(0xfffe);
      final questions = await _questions(id, name);
      final open = socket..broadcastEnabled = true;
      open.listen((_) {
        for (
          var reply = open.receive();
          reply != null;
          reply = open.receive()
        ) {
          offer(readAddresses(reply.data, id));
        }
      }, onError: (Object _) {});
      void ask() {
        for (final (packet, address, port) in questions) {
          try {
            open.send(packet, InternetAddress(address), port);
          } on SocketException {
            // Mạng không cho gửi kiểu này.
          }
        }
      }

      ask();
      // Gói tin trong mạng Wi-Fi có thể bị rơi nên hỏi lại vài lần.
      repeat = Timer.periodic(const Duration(seconds: 1), (_) => ask());
    }
    return await found.future.timeout(timeout, onTimeout: () => null);
  } on SocketException {
    return await found.future.timeout(timeout, onTimeout: () => null);
  } finally {
    repeat?.cancel();
    socket?.close();
  }
}

Future<List<(List<int>, String, int)>> _questions(int id, String name) async {
  final netBios = netBiosQuery(id, name);
  return [
    (dnsQuery(id, '$name.local'), '224.0.0.251', 5353), // mDNS
    (dnsQuery(id, name), '224.0.0.252', 5355), // LLMNR
    if (netBios != null)
      for (final address in await _broadcastAddresses())
        (netBios, address, 137),
  ];
}

/// Dart không cho biết mặt nạ mạng, nên đoán là /24 như hầu hết mạng nhà, kèm
/// địa chỉ gửi cho mọi máy.
Future<Set<String>> _broadcastAddresses() async => {
  '255.255.255.255',
  for (final interface in await NetworkInterface.list(
    type: InternetAddressType.IPv4,
  ))
    for (final address in interface.addresses)
      if (isHomeAddress(address.address))
        [...address.address.split('.').take(3), '255'].join('.'),
};
