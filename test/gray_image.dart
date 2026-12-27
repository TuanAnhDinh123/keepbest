import 'dart:typed_data';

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
