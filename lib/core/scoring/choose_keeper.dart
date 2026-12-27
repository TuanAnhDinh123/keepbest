import 'package:keepbest/core/photo_info.dart';

/// Chọn tấm nên giữ: ưu tiên ảnh yêu thích, rồi độ phân giải, rồi dung lượng.
/// Nếu bằng nhau hết thì lấy tấm đứng trước.
///
/// Nhóm có ảnh yêu thích thì tấm giữ luôn là một ảnh yêu thích; có nhiều ảnh
/// yêu thích thì so độ phân giải và dung lượng giữa chúng. Các ảnh yêu thích
/// còn lại không bị chọn sẵn để xóa (xem `DuplicateSelection.isSelected`).
///
/// Độ nét (Laplacian) sẽ được thêm vào sau, xem docs/PLAN.md mục 4.5.
PhotoInfo chooseKeeper(Iterable<PhotoInfo> photos) {
  return photos.reduce(
    (best, photo) => _compare(photo, best) > 0 ? photo : best,
  );
}

int _compare(PhotoInfo a, PhotoInfo b) {
  if (a.isFavorite != b.isFavorite) return a.isFavorite ? 1 : -1;
  final byResolution = a.resolution.compareTo(b.resolution);
  if (byResolution != 0) return byResolution;
  return a.fileSize.compareTo(b.fileSize);
}
