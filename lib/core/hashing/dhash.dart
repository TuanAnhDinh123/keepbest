import 'dart:math' as math;
import 'dart:typed_data';

/// Ảnh đã giải mã, mỗi pixel 4 byte theo thứ tự đỏ, xanh lá, xanh dương, alpha.
class RgbaImage {
  const RgbaImage(this.bytes, this.width, this.height);

  final Uint8List bytes;
  final int width;
  final int height;
}

const int _columns = 9;
const int _rows = 8;

/// Tính dấu vân tay 64 bit: thu ảnh về 9x8 pixel xám, rồi so từng pixel với
/// pixel bên phải (sáng hơn thì bit là 1).
int computeDHash(RgbaImage image) {
  if (image.width <= 0 ||
      image.height <= 0 ||
      image.bytes.length < image.width * image.height * 4) {
    throw ArgumentError('Dữ liệu ảnh không hợp lệ');
  }
  final gray = _shrinkToGray(image);
  var hash = 0;
  for (var y = 0; y < _rows; y++) {
    for (var x = 0; x < _columns - 1; x++) {
      final i = y * _columns + x;
      hash = (hash << 1) | (gray[i] > gray[i + 1] ? 1 : 0);
    }
  }
  return hash;
}

/// Tính dấu vân tay cho nhiều ảnh. Ảnh `null` hoặc hỏng cho kết quả `null`.
List<int?> computeDHashes(List<RgbaImage?> images) {
  return images.map((image) {
    if (image == null) return null;
    try {
      return computeDHash(image);
    } on ArgumentError {
      return null;
    }
  }).toList();
}

/// Số bit khác nhau giữa hai dấu vân tay (0 đến 64).
int hammingDistance(int a, int b) {
  var diff = a ^ b;
  var count = 0;
  while (diff != 0) {
    diff &= diff - 1; // xóa bit 1 thấp nhất
    count++;
  }
  return count;
}

/// Thu nhỏ bằng cách lấy độ sáng trung bình của từng ô.
List<double> _shrinkToGray(RgbaImage image) {
  final result = List<double>.filled(_columns * _rows, 0);
  for (var row = 0; row < _rows; row++) {
    final top = row * image.height ~/ _rows;
    final bottom = math.max(top + 1, (row + 1) * image.height ~/ _rows);
    for (var column = 0; column < _columns; column++) {
      final left = column * image.width ~/ _columns;
      final right = math.max(left + 1, (column + 1) * image.width ~/ _columns);

      var sum = 0;
      for (var y = top; y < bottom; y++) {
        for (var x = left; x < right; x++) {
          final i = (y * image.width + x) * 4;
          sum +=
              299 * image.bytes[i] +
              587 * image.bytes[i + 1] +
              114 * image.bytes[i + 2];
        }
      }
      result[row * _columns + column] = sum / ((bottom - top) * (right - left));
    }
  }
  return result;
}
