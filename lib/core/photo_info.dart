import 'package:keepbest/core/analysis/photo_analysis.dart';
import 'package:keepbest/core/layout/photo_layout.dart';

/// Tổng dung lượng, tính bằng byte.
int totalBytes(Iterable<PhotoInfo> photos) =>
    photos.fold(0, (total, photo) => total + photo.fileSize);

/// Thông tin một tấm ảnh, đủ để gom nhóm, chọn tấm giữ lại và phân loại.
class PhotoInfo {
  const PhotoInfo({
    required this.id,
    required this.takenAt,
    required this.width,
    required this.height,
    this.modifiedAt = 0,
    this.fileSize = 0,
    this.isFavorite = false,
    this.isScreenshot = false,
    this.hash,
    this.analysis,
  });

  final String id;
  final DateTime takenAt;

  /// Kích thước đã xoay đúng chiều như khi xem ảnh.
  final int width;
  final int height;

  /// Thời gian sửa đổi (giây, unix), `0` nếu chưa biết.
  final int modifiedAt;

  /// Dung lượng tính bằng byte, `0` nếu chưa biết.
  final int fileSize;
  final bool isFavorite;

  /// Ảnh chụp màn hình, theo thông tin hoặc thư mục của hệ thống.
  final bool isScreenshot;

  /// Dấu vân tay dHash 64 bit, `null` nếu chưa tính hoặc không đọc được ảnh.
  final int? hash;

  /// Các chỉ số tính từ pixel, `null` nếu chưa tính hoặc không đọc được ảnh.
  final PhotoAnalysis? analysis;

  int get resolution => width * height;

  /// Tỉ lệ rộng / cao của ô ảnh khi hiển thị.
  double get ratio => tileRatio(width, height);

  PhotoInfo withScanResult({
    required PhotoAnalysis? analysis,
    required int fileSize,
  }) {
    return PhotoInfo(
      id: id,
      takenAt: takenAt,
      width: width,
      height: height,
      modifiedAt: modifiedAt,
      fileSize: fileSize,
      isFavorite: isFavorite,
      isScreenshot: isScreenshot,
      hash: analysis?.hash,
      analysis: analysis,
    );
  }
}
