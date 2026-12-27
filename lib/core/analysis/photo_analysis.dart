import 'dart:math' as math;
import 'dart:typed_data';

import 'package:keepbest/core/hashing/dhash.dart';

/// Phiên bản cách tính trong [analyzePhoto].
///
/// Tăng số này mỗi khi đổi cách tính dấu vân tay, độ nét, độ sáng hoặc đổi kích
/// thước thumbnail đầu vào, để kết quả cũ trong cache bị bỏ và ảnh được phân
/// tích lại.
const int analysisVersion = 2;

/// Cạnh ngắn của ảnh khi đo độ nét. Mọi ảnh được đưa về cùng cỡ này, vì cùng
/// một tấm ảnh mà to nhỏ khác nhau thì cho độ nét khác nhau.
const int sharpnessShortSide = 256;

/// Cạnh của mỗi vùng vuông khi đo độ nét theo vùng, tính bằng pixel.
const int sharpnessRegionSize = 32;

/// [PhotoAnalysis.highlight] bỏ qua phần pixel sáng nhất này (0,1%), để vài
/// điểm nhiễu không bị coi là vùng sáng.
const double highlightIgnoredFraction = 0.001;

/// Các chỉ số tính từ pixel của một tấm ảnh.
class PhotoAnalysis {
  const PhotoAnalysis({
    required this.hash,
    required this.sharpness,
    required this.brightness,
    required this.regionSharpness,
    required this.contrast,
    required this.highlight,
  });

  /// Dấu vân tay dHash 64 bit.
  final int hash;

  /// Phương sai của bộ lọc Laplacian, càng cao thì ảnh càng nét.
  final double sharpness;

  /// Độ sáng trung bình, từ 0 (đen) đến 255 (trắng).
  final double brightness;

  /// Độ nét của vùng nét nhất trong ảnh. Ảnh xóa phông có chủ thể rõ nét vẫn
  /// cho số cao. `null` nếu ảnh quá nhỏ để đo.
  final double? regionSharpness;

  /// Độ lệch chuẩn của độ sáng. Ảnh trơn (tường, trời) có số thấp, khi đó
  /// không đủ căn cứ để nói ảnh nét hay mờ.
  final double contrast;

  /// Độ sáng của vùng sáng nhất, từ 0 đến 255. Ảnh đêm có đèn cho số cao.
  final double highlight;
}

PhotoAnalysis analyzePhoto(RgbaImage image) {
  final hash = computeDHash(image); // cũng kiểm tra dữ liệu ảnh hợp lệ
  final gray = _toGray(image);
  final brightness = gray.fold(0.0, (sum, value) => sum + value) / gray.length;
  final variance =
      gray.fold(0.0, (sum, value) => sum + math.pow(value - brightness, 2)) /
      gray.length;
  return PhotoAnalysis(
    hash: hash,
    sharpness: _laplacianVariance(gray, image.width, image.height),
    brightness: brightness,
    regionSharpness: _regionSharpness(gray, image.width, image.height),
    contrast: math.sqrt(variance),
    highlight: _highlight(gray),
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

double _highlight(Float64List gray) {
  final sorted = Float64List.fromList(gray)..sort();
  final ignored = (sorted.length * highlightIgnoredFraction).ceil();
  return sorted[math.max(0, sorted.length - 1 - ignored)];
}

/// Đưa ảnh về cùng cỡ, chia thành các vùng vuông rồi lấy độ nét cao nhất.
double? _regionSharpness(Float64List gray, int width, int height) {
  final shortSide = math.min(width, height);
  // Phóng to ảnh nhỏ sẽ làm ảnh nét thành mờ, nên không đo. Cho phép lệch vài
  // pixel do hệ thống làm tròn khi tạo thumbnail.
  if (shortSide < sharpnessShortSide * 0.95) return null;
  if (shortSide > sharpnessShortSide) {
    final newWidth = (width * sharpnessShortSide / shortSide).round();
    final newHeight = (height * sharpnessShortSide / shortSide).round();
    gray = _shrink(gray, width, height, newWidth, newHeight);
    width = newWidth;
    height = newHeight;
  }

  // Hàng và cột cuối dịch vào trong để phủ hết ảnh mà vùng nào cũng cùng cỡ.
  List<int> starts(int length) => [
    for (var i = 0; i + sharpnessRegionSize < length; i += sharpnessRegionSize)
      i,
    length - sharpnessRegionSize,
  ];
  var sharpest = 0.0;
  for (final top in starts(height)) {
    for (final left in starts(width)) {
      sharpest = math.max(
        sharpest,
        _laplacianVariance(
          gray,
          width,
          height,
          left: left,
          top: top,
          right: left + sharpnessRegionSize,
          bottom: top + sharpnessRegionSize,
        ),
      );
    }
  }
  return sharpest;
}

/// Thu nhỏ bằng cách lấy trung bình từng ô.
Float64List _shrink(
  Float64List gray,
  int width,
  int height,
  int newWidth,
  int newHeight,
) {
  final result = Float64List(newWidth * newHeight);
  for (var row = 0; row < newHeight; row++) {
    final top = row * height ~/ newHeight;
    final bottom = (row + 1) * height ~/ newHeight;
    for (var column = 0; column < newWidth; column++) {
      final left = column * width ~/ newWidth;
      final right = (column + 1) * width ~/ newWidth;
      var sum = 0.0;
      for (var y = top; y < bottom; y++) {
        for (var x = left; x < right; x++) {
          sum += gray[y * width + x];
        }
      }
      result[row * newWidth + column] = sum / ((bottom - top) * (right - left));
    }
  }
  return result;
}

/// So mỗi pixel với 4 pixel kề bên, trong cả ảnh hoặc chỉ trong một vùng. Ảnh
/// nhỏ hơn 3x3 thì không đo được, trả 0.
double _laplacianVariance(
  Float64List gray,
  int width,
  int height, {
  int left = 0,
  int top = 0,
  int? right,
  int? bottom,
}) {
  if (width < 3 || height < 3) return 0;
  // Pixel ở mép ảnh không đủ 4 pixel kề bên.
  final startX = math.max(1, left);
  final startY = math.max(1, top);
  final endX = math.min(width - 1, right ?? width);
  final endY = math.min(height - 1, bottom ?? height);
  var sum = 0.0;
  var sumOfSquares = 0.0;
  for (var y = startY; y < endY; y++) {
    for (var x = startX; x < endX; x++) {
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
  final count = (endX - startX) * (endY - startY);
  final mean = sum / count;
  return sumOfSquares / count - mean * mean;
}
