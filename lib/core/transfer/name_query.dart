import 'dart:convert';
import 'dart:typed_data';

/// Tạo và đọc các gói tin hỏi "máy tên này có địa chỉ nào?" trong mạng nhà.
/// Windows trả lời ba kiểu hỏi: mDNS, LLMNR (cùng dạng gói DNS) và NetBIOS.

const _typeA = 1;
const _typeNetBios = 0x20;
const _classInternet = 1;

/// Câu hỏi địa chỉ IPv4 của [name], dùng cho mDNS (`ten-may.local`) và LLMNR.
Uint8List dnsQuery(int id, String name) => _query(id, 0, [
  for (final label in name.split('.')) utf8.encode(label),
], _typeA);

/// Câu hỏi NetBIOS, `null` nếu tên không hợp với NetBIOS.
Uint8List? netBiosQuery(int id, String name) {
  if (name.isEmpty || name.codeUnits.any((c) => c <= 0x20 || c > 0x7e)) {
    return null;
  }
  // Tên NetBIOS dài tối đa 15 ký tự, Windows tự cắt. Byte thứ 16 = 0x20 là dịch
  // vụ chia sẻ file. Mỗi byte được viết thành hai chữ cái.
  final padded = [...name.toUpperCase().padRight(15).codeUnits.take(15), 0x20];
  const broadcast = 0x0110;
  return _query(id, broadcast, [
    [
      for (final byte in padded) ...[0x41 + (byte >> 4), 0x41 + (byte & 15)],
    ],
  ], _typeNetBios);
}

Uint8List _query(int id, int flags, List<List<int>> labels, int type) {
  final header = ByteData(12)
    ..setUint16(0, id)
    ..setUint16(2, flags)
    ..setUint16(4, 1);
  return Uint8List.fromList([
    ...header.buffer.asUint8List(),
    for (final label in labels) ...[label.length, ...label],
    0,
    ...[0, type],
    ...[0, _classInternet],
  ]);
}

/// Các địa chỉ IPv4 trong gói trả lời cho câu hỏi [id]. Rỗng nếu gói hỏng hoặc
/// không phải câu trả lời của mình.
List<String> readAddresses(Uint8List packet, int id) {
  try {
    final data = ByteData.sublistView(packet);
    const isResponse = 0x8000;
    const errorMask = 0x000f;
    final flags = data.getUint16(2);
    if (data.getUint16(0) != id ||
        flags & isResponse == 0 ||
        flags & errorMask != 0) {
      return const [];
    }
    var at = 12;
    for (var i = data.getUint16(4); i > 0; i--) {
      at = _skipName(packet, at) + 4;
    }
    final found = <String>[];
    for (var i = data.getUint16(6); i > 0; i--) {
      at = _skipName(packet, at);
      final type = data.getUint16(at);
      final length = data.getUint16(at + 8);
      final start = at + 10;
      at = start + length;
      if (type == _typeA && length == 4) {
        found.add(packet.sublist(start, at).join('.'));
      } else if (type == _typeNetBios) {
        // Mỗi địa chỉ có hai byte cờ đứng trước.
        for (var p = start; p + 6 <= at; p += 6) {
          found.add(packet.sublist(p + 2, p + 6).join('.'));
        }
      }
    }
    return found;
  } on RangeError {
    return const [];
  }
}

int _skipName(Uint8List packet, int at) {
  while (true) {
    final length = packet[at];
    if (length == 0) return at + 1;
    if (length >= 0xc0) return at + 2; // trỏ tới tên đã có ở trước
    at += length + 1;
  }
}

/// Địa chỉ nằm trong mạng nhà (hoặc chính máy này), không phải trên Internet.
bool isHomeAddress(String address) {
  final parts = address.split('.').map(int.tryParse).toList();
  return switch (parts) {
    [10 || 127, _, _, _] => true,
    [192, 168, _, _] || [169, 254, _, _] => true,
    [172, final int second, _, _] => second >= 16 && second < 32,
    _ => false,
  };
}
