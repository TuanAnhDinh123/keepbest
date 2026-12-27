import 'package:flutter_test/flutter_test.dart';
import 'package:keepbest/core/hashing/dhash.dart';

import '../gray_image.dart';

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
