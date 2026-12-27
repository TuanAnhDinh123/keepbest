/// Thông tin một clip, đủ để xếp theo dung lượng và gợi ý clip nên xóa.
class VideoInfo {
  const VideoInfo({
    required this.id,
    required this.takenAt,
    this.duration,
    this.modifiedAt = 0,
    this.fileSize = 0,
    this.isFavorite = false,
    this.isLocal = true,
    this.hash,
  });

  final String id;
  final DateTime takenAt;

  /// Thời lượng, làm tròn xuống theo giây. `Duration.zero` là chưa tới một giây,
  /// `null` là hệ thống không cho biết.
  final Duration? duration;

  /// Thời gian sửa đổi (giây, unix), `0` nếu chưa biết.
  final int modifiedAt;

  /// Dung lượng tính bằng byte, `0` nếu chưa biết.
  final int fileSize;
  final bool isFavorite;

  /// `false` nếu clip chỉ nằm trên đám mây. App không tự tải clip đó về.
  final bool isLocal;

  /// SHA-256 của toàn bộ nội dung, `null` nếu chưa tính. Chỉ tính cho clip có
  /// clip khác cùng dung lượng và thời lượng.
  final String? hash;

  VideoInfo copyWith({int? fileSize, String? hash}) => VideoInfo(
    id: id,
    takenAt: takenAt,
    duration: duration,
    modifiedAt: modifiedAt,
    fileSize: fileSize ?? this.fileSize,
    isFavorite: isFavorite,
    isLocal: isLocal,
    hash: hash ?? this.hash,
  );
}

/// Tổng dung lượng, tính bằng byte.
int totalVideoBytes(Iterable<VideoInfo> videos) =>
    videos.fold(0, (total, video) => total + video.fileSize);
