import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:keepbest/core/hashing/dhash.dart';

/// Tạo ảnh xám, [brightness] trả về độ sáng 0–255 theo vị trí 0.0–1.0.
RgbaImage grayImage(
  int width,
  int height,
  int Function(double x, double y) brightness,
) {
  final bytes = Uint8List(width * height * 4);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final value = brightness(x / width, y / height);
      bytes.fillRange((y * width + x) * 4, (y * width + x) * 4 + 3, value);
      bytes[(y * width + x) * 4 + 3] = 255;
    }
  }
  return RgbaImage(bytes, width, height);
}

void main() {
  group('computeDHash', () {
    test('sáng dần từ trái sang phải cho toàn bit 0', () {
      expect(computeDHash(grayImage(90, 80, (x, y) => (x * 255).round())), 0);
    });

    test('tối dần từ trái sang phải cho toàn bit 1', () {
      final hash = computeDHash(
        grayImage(90, 80, (x, y) => 255 - (x * 255).round()),
      );
      expect(hammingDistance(hash, 0), 64);
    });

    test('ảnh đổi kích thước vẫn có dấu vân tay gần như giống hệt', () {
      int pattern(double x, double y) => (x < 0.5) == (y < 0.5) ? 220 : 40;
      final large = computeDHash(grayImage(360, 320, pattern));
      final small = computeDHash(grayImage(90, 80, pattern));
      expect(hammingDistance(large, small), lessThanOrEqualTo(2));
    });

    test('ảnh nhỏ hơn 9x8 không bị lỗi', () {
      expect(computeDHash(grayImage(1, 1, (x, y) => 100)), 0);
    });

    test('ảnh lỗi trong danh sách cho kết quả null', () {
      final hashes = computeDHashes([
        null,
        RgbaImage(Uint8List(0), 10, 10),
        grayImage(9, 8, (x, y) => 100),
      ]);
      expect(hashes, [null, null, 0]);
    });
  });

  group('hammingDistance', () {
    test('đếm đúng số bit khác nhau', () {
      expect(hammingDistance(5, 5), 0);
      expect(hammingDistance(0, 7), 3);
      expect(hammingDistance(0, -1), 64);
      expect(hammingDistance(0, 1 << 63), 1);
    });
  });
}
