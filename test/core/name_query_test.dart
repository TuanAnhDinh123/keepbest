import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:keepbest/core/transfer/name_query.dart';

void main() {
  /// Biến câu hỏi thành câu trả lời có một bản ghi kiểu [type].
  Uint8List answer(Uint8List query, int type, List<int> data) {
    final reply = Uint8List.fromList([
      ...query,
      ...[0xc0, 12], // tên: trỏ về câu hỏi
      ...[0, type, 0, 1, 0, 0, 0, 60, 0, data.length],
      ...data,
    ]);
    reply[2] = 0x84;
    reply[7] = 1;
    return reply;
  }

  test('đọc câu trả lời mDNS và NetBIOS', () {
    final dns = dnsQuery(7, 'pc.local');
    expect(dns.sublist(12), [
      ...[2, ...'pc'.codeUnits, 5, ...'local'.codeUnits, 0],
      ...[0, 1, 0, 1],
    ]);
    final reply = answer(dns, 1, [192, 168, 1, 10]);
    expect(readAddresses(reply, 7), ['192.168.1.10']);
    expect(readAddresses(reply, 8), isEmpty);
    expect(readAddresses(dns, 7), isEmpty);

    final netBios = netBiosQuery(7, 'pc')!;
    expect(netBios[12], 32);
    expect(String.fromCharCodes(netBios.sublist(13, 17)), 'FAED');
    expect(
      readAddresses(
        answer(netBios, 0x20, [0, 0, 10, 0, 0, 5, 0, 0, 192, 168, 1, 10]),
        7,
      ),
      ['10.0.0.5', '192.168.1.10'],
    );
  });

  test('gói hỏng thì bỏ qua', () {
    final reply = answer(dnsQuery(7, 'pc'), 1, [192, 168, 1, 10]);
    for (var length = 0; length < reply.length; length++) {
      expect(readAddresses(reply.sublist(0, length), 7), isEmpty);
    }
    expect(netBiosQuery(7, 'máy'), isNull);
  });

  test('phân biệt mạng nhà với Internet', () {
    for (final address in ['192.168.1.10', '10.0.0.2', '172.20.1.1']) {
      expect(isHomeAddress(address), isTrue, reason: address);
    }
    for (final address in ['8.8.8.8', '172.32.0.1', '192.169.1.1', 'pc']) {
      expect(isHomeAddress(address), isFalse, reason: address);
    }
  });
}
