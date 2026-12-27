import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:keepbest/core/analysis/photo_analysis.dart';
import 'package:keepbest/core/hashing/dhash.dart';

import '../gray_image.dart';

void main() {
  test('độ sáng trung bình: đen 0, trắng 255, nửa đen nửa trắng ở giữa', () {
    double brightness(int Function(double x, double y) pattern) =>
        analyzePhoto(grayImage(40, 40, pattern)).brightness;
    expect(brightness((x, y) => 0), 0);
    expect(brightness((x, y) => 255), closeTo(255, 0.001));
    expect(brightness((x, y) => x < 0.5 ? 0 : 255), closeTo(127.5, 0.001));
  });

  test('ảnh nét có độ nét cao hơn ảnh mờ, ảnh trơn bằng 0', () {
    double sharpness(int Function(double x, double y) pattern) =>
        analyzePhoto(grayImage(64, 64, pattern)).sharpness;
    final sharp = sharpness((x, y) => (x * 8).floor().isEven ? 40 : 220);
    final blurry = sharpness(
      (x, y) => (130 + 90 * math.sin(x * 8 * math.pi)).round(),
    );
    expect(sharp, greaterThan(blurry * 5));
    expect(sharpness((x, y) => 100), closeTo(0, 0.001));
  });

  test('ảnh quá nhỏ để đo độ nét không bị lỗi', () {
    expect(analyzePhoto(grayImage(2, 2, (x, y) => 100)).sharpness, 0);
  });

  test('ảnh lỗi trong danh sách cho kết quả null', () {
    final results = analyzePhotos([
      null,
      RgbaImage(Uint8List(0), 10, 10),
      grayImage(9, 8, (x, y) => 100),
    ]);
    expect([for (final r in results) r?.hash], [null, null, 0]);
  });
}
