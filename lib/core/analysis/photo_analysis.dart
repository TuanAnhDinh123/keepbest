import 'dart:typed_data';

import 'package:keepbest/core/hashing/dhash.dart';

/// Phiên bản cách tính trong [analyzePhoto].
///
/// Tăng số này mỗi khi đổi cách tính dấu vân tay, độ nét, độ sáng hoặc đổi kích
/// thước thumbnail đầu vào, để kết quả cũ trong cache bị bỏ và ảnh được phân
/// tích lại.
const int analysisVersion = 1;

/// Các chỉ số tính từ pixel của một tấm ảnh.
class PhotoAnalysis {
  const PhotoAnalysis({
    required this.hash,
    required this.sharpness,
    required this.brightness,
  });

  /// Dấu vân tay dHash 64 bit.
  final int hash;

  /// Phương sai của bộ lọc Laplacian, càng cao thì ảnh càng nét.
  final double sharpness;

  /// Độ sáng trung bình, từ 0 (đen) đến 255 (trắng).
  final double brightness;
}

PhotoAnalysis analyzePhoto(RgbaImage image) {
  final hash = computeDHash(image); // cũng kiểm tra dữ liệu ảnh hợp lệ
  final gray = _toGray(image);
  return PhotoAnalysis(
    hash: hash,
    sharpness: _laplacianVariance(gray, image.width, image.height),
    brightness: gray.fold(0.0, (sum, value) => sum + value) / gray.length,
  );
}

/// Phân tích nhiều ảnh. Ảnh `null` hoặc hỏng cho kết quả `null`.
List<PhotoAnalysis?> analyzePhotos(List<RgbaImage?> images) {
  return images.map((image) {
    if (image == null) return null;
    try {
      return analyzePhoto(image);
    } on ArgumentError {
      return null;
    }
  }).toList();
}

Float64List _toGray(RgbaImage image) {
  final bytes = image.bytes;
  final gray = Float64List(image.width * image.height);
  for (var i = 0; i < gray.length; i++) {
    final p = i * 4;
    gray[i] = (299 * bytes[p] + 587 * bytes[p + 1] + 114 * bytes[p + 2]) / 1000;
  }
  return gray;
}

/// So mỗi pixel với 4 pixel kề bên. Ảnh nhỏ hơn 3x3 thì không đo được, trả 0.
double _laplacianVariance(Float64List gray, int width, int height) {
  if (width < 3 || height < 3) return 0;
  var sum = 0.0;
  var sumOfSquares = 0.0;
  for (var y = 1; y < height - 1; y++) {
    for (var x = 1; x < width - 1; x++) {
      final i = y * width + x;
      final value =
          gray[i - width] +
          gray[i + width] +
          gray[i - 1] +
          gray[i + 1] -
          4 * gray[i];
      sum += value;
      sumOfSquares += value * value;
    }
  }
  final count = (width - 2) * (height - 2);
  final mean = sum / count;
  return sumOfSquares / count - mean * mean;
}
