/// Thông tin một tấm ảnh, đủ để gom nhóm và chọn tấm giữ lại.
class PhotoInfo {
  const PhotoInfo({
    required this.id,
    required this.takenAt,
    required this.width,
    required this.height,
    this.fileSize = 0,
    this.isFavorite = false,
    this.hash,
  });

  final String id;
  final DateTime takenAt;
  final int width;
  final int height;

  /// Dung lượng tính bằng byte, `0` nếu chưa biết.
  final int fileSize;
  final bool isFavorite;

  /// Dấu vân tay dHash 64 bit, `null` nếu chưa tính hoặc không đọc được ảnh.
  final int? hash;

  int get resolution => width * height;

  PhotoInfo withScanResult({required int? hash, required int fileSize}) {
    return PhotoInfo(
      id: id,
      takenAt: takenAt,
      width: width,
      height: height,
      fileSize: fileSize,
      isFavorite: isFavorite,
      hash: hash,
    );
  }
}
