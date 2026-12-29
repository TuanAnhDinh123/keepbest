import 'package:keepbest/core/photo_info.dart';
import 'package:keepbest/data/photo_library.dart';
import 'package:keepbest/features/duplicates/photo_thumbnail.dart';
import 'package:keepbest/ui/app_colors.dart';
import 'package:keepbest/ui/strings.dart';
import 'package:material_ui/material_ui.dart';

/// Một ô ảnh trong nhóm: ảnh giữ có viền và dấu tích xanh ngọc, ảnh sẽ xóa bị
/// tối đi và có thùng rác đỏ cam.
///
/// Chạm vào ảnh để đổi giữa giữ và xóa, chạm biểu tượng ở góc để xem lớn.
class PhotoTile extends StatelessWidget {
  const PhotoTile({
    super.key,
    required this.library,
    required this.photo,
    required this.isSelected,
    required this.isSuggested,
    required this.isNew,
    required this.wasKept,
    required this.onOpen,
    required this.onToggle,
    this.isLarge = false,
  });

  final PhotoLibrary library;
  final PhotoInfo photo;

  /// Ô ảnh to trong nhóm: dùng thumbnail nét hơn và ghi rõ chữ “Nên giữ”.
  final bool isLarge;

  /// Đang được chọn để xóa.
  final bool isSelected;

  /// Tấm app đề xuất giữ.
  final bool isSuggested;

  /// Ảnh mới, giống các ảnh đã được quyết định giữ.
  final bool isNew;

  /// Đã được quyết định giữ ở lần xử lý trước.
  final bool wasKept;
  final VoidCallback onOpen;
  final VoidCallback onToggle;

  static const _radius = BorderRadius.all(Radius.circular(14));

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onToggle,
      child: ClipRRect(
        borderRadius: _radius,
        child: Stack(
          fit: StackFit.expand,
          children: [
            PhotoThumbnail(
              // Ảnh nhỏ được đưa lên làm ảnh lớn thì phải tải lại bản nét hơn.
              key: ValueKey(isLarge),
              library: library,
              photoId: photo.id,
              large: isLarge,
            ),
            AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              decoration: BoxDecoration(
                color: isSelected
                    ? AppColors.background.withValues(alpha: 0.5)
                    : Colors.transparent,
                borderRadius: _radius,
                border: isSelected
                    ? null
                    : Border.all(color: AppColors.keep, width: 3),
              ),
            ),
            Positioned(
              top: 0,
              right: 0,
              child: ViewLargeButton(onOpen: onOpen),
            ),
            Positioned(
              left: 7,
              right: 7,
              bottom: 7,
              child: Row(
                children: [
                  isSelected
                      ? const PhotoBadge.delete()
                      : const PhotoBadge.keep(),
                  // Ô hẹp hoặc chữ to theo cài đặt máy thì thu lại cho vừa.
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Row(
                        children: [
                          if (photo.isFavorite)
                            const _Hint(
                              Icons.favorite,
                              AppColors.favorite,
                              Strings.favorite,
                            ),
                          if (isNew)
                            const _Hint(
                              Icons.fiber_new,
                              AppColors.newPhoto,
                              Strings.newPhoto,
                            ),
                          if (wasKept)
                            const _Hint(
                              Icons.bookmark,
                              Colors.white,
                              Strings.keptBefore,
                            ),
                          if (isSuggested)
                            isLarge
                                ? const _SuggestedLabel()
                                : const _Hint(
                                    Icons.auto_awesome,
                                    Colors.white,
                                    Strings.suggested,
                                  ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Dấu tròn cho biết ảnh được giữ hay sẽ bị xóa, phân biệt bằng cả màu và hình.
class PhotoBadge extends StatelessWidget {
  const PhotoBadge.keep({super.key, this.size = 26}) : isDelete = false;
  const PhotoBadge.delete({super.key, this.size = 26}) : isDelete = true;

  final double size;
  final bool isDelete;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: isDelete ? AppColors.delete : AppColors.keep,
      ),
      child: Icon(
        isDelete ? Icons.delete_outline : Icons.check,
        size: size * 0.65,
        color: isDelete ? AppColors.onDelete : AppColors.onKeep,
        semanticLabel: isDelete ? Strings.delete : Strings.keep,
      ),
    );
  }
}

/// Biểu tượng ở góc ô ảnh, chạm để xem lớn.
class ViewLargeButton extends StatelessWidget {
  const ViewLargeButton({super.key, required this.onOpen});

  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onOpen,
      child: const Padding(
        // Phần đệm giúp vùng bấm rộng hơn biểu tượng.
        padding: EdgeInsets.fromLTRB(18, 8, 8, 18),
        child: Icon(
          Icons.open_in_full,
          size: 18,
          color: Colors.white,
          semanticLabel: Strings.viewLarge,
          shadows: [Shadow(blurRadius: 6)],
        ),
      ),
    );
  }
}

/// Biểu tượng nhỏ nói thêm về ảnh: yêu thích, mới, đã giữ, đề xuất.
class _Hint extends StatelessWidget {
  const _Hint(this.icon, this.color, this.label);

  final IconData icon;
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 3),
      child: Icon(
        icon,
        size: 17,
        color: color,
        semanticLabel: label,
        shadows: const [Shadow(blurRadius: 6)],
      ),
    );
  }
}

/// Nhãn “Nên giữ” trên ảnh lớn của nhóm.
class _SuggestedLabel extends StatelessWidget {
  const _SuggestedLabel();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(left: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: ShapeDecoration(
        color: AppColors.background.withValues(alpha: 0.82),
        shape: const StadiumBorder(),
      ),
      child: const Row(
        children: [
          Icon(Icons.auto_awesome, size: 13, color: Colors.white),
          SizedBox(width: 5),
          Text(
            Strings.suggested,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
