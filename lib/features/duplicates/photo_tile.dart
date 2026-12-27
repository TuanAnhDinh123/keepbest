import 'package:keepbest/core/photo_info.dart';
import 'package:keepbest/data/photo_library.dart';
import 'package:keepbest/features/duplicates/photo_thumbnail.dart';
import 'package:keepbest/ui/app_colors.dart';
import 'package:keepbest/ui/strings.dart';
import 'package:material_ui/material_ui.dart';

/// Một ô ảnh trong nhóm: ảnh giữ có viền xanh, ảnh sẽ xóa bị tối đi và có nhãn
/// đỏ.
///
/// Chạm vào ảnh để đổi giữa giữ và xóa, chạm kính lúp ở góc để xem lớn.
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
  });

  final PhotoLibrary library;
  final PhotoInfo photo;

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

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onToggle,
      child: Stack(
        fit: StackFit.expand,
        children: [
          PhotoThumbnail(library: library, photoId: photo.id),
          if (isSelected)
            const ColoredBox(color: Color(0x77000000))
          else
            DecoratedBox(
              decoration: BoxDecoration(
                border: Border.all(color: AppColors.keep, width: 4),
              ),
            ),
          if (photo.isFavorite)
            const Positioned(
              top: 6,
              left: 6,
              child: Icon(
                Icons.favorite,
                color: Colors.pinkAccent,
                size: 20,
                semanticLabel: Strings.favorite,
                shadows: [Shadow(blurRadius: 4)],
              ),
            ),
          Positioned(top: 0, right: 0, child: ViewLargeButton(onOpen: onOpen)),
          Positioned(
            left: 6,
            right: 6,
            bottom: 6,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                if (isNew) const _Label(Strings.newPhoto, AppColors.newPhoto),
                if (wasKept)
                  const _Label(Strings.keptBefore, Color(0x99000000)),
                if (isSuggested)
                  const _Label(Strings.suggested, Color(0x99000000)),
                isSelected
                    ? const _Label(Strings.delete, AppColors.delete)
                    : const _Label(Strings.keep, AppColors.keep),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Kính lúp ở góc ô ảnh, chạm để xem lớn.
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
        padding: EdgeInsets.fromLTRB(16, 6, 6, 16),
        child: Icon(
          Icons.zoom_in,
          color: Colors.white,
          semanticLabel: Strings.viewLarge,
          shadows: [Shadow(blurRadius: 4)],
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text, this.color);

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 11,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }
}
