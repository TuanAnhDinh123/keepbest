import 'dart:typed_data';

import 'package:keepbest/core/photo_info.dart';
import 'package:keepbest/data/photo_library.dart';
import 'package:keepbest/ui/app_colors.dart';
import 'package:keepbest/ui/strings.dart';
import 'package:material_ui/material_ui.dart';

/// Một ô ảnh trong nhóm: tấm giữ có viền xanh, tấm sẽ xóa có dấu tích đỏ.
///
/// Chạm vào ảnh để xem lớn, chạm ô tích ở góc để chọn hoặc bỏ chọn.
class PhotoTile extends StatefulWidget {
  const PhotoTile({
    super.key,
    required this.library,
    required this.photo,
    required this.isKeeper,
    required this.isSelected,
    required this.onOpen,
    required this.onToggle,
    required this.onKeep,
  });

  final PhotoLibrary library;
  final PhotoInfo photo;
  final bool isKeeper;
  final bool isSelected;
  final VoidCallback onOpen;
  final VoidCallback onToggle;
  final VoidCallback onKeep;

  @override
  State<PhotoTile> createState() => _PhotoTileState();
}

class _PhotoTileState extends State<PhotoTile> {
  late final Future<Uint8List?> _thumbnail = widget.library.loadThumbnail(
    widget.photo.id,
  );

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onOpen,
      child: Stack(
        fit: StackFit.expand,
        children: [
          _buildImage(),
          if (widget.isSelected) const ColoredBox(color: Color(0x55000000)),
          if (widget.isKeeper)
            DecoratedBox(
              decoration: BoxDecoration(
                border: Border.all(color: AppColors.keep, width: 4),
              ),
            ),
          if (widget.photo.isFavorite)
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
          if (!widget.isKeeper)
            Positioned(top: 0, right: 0, child: _buildCheckbox()),
          Positioned(left: 0, bottom: 0, child: _buildKeepLabel()),
        ],
      ),
    );
  }

  Widget _buildImage() {
    return FutureBuilder<Uint8List?>(
      future: _thumbnail,
      builder: (context, snapshot) {
        final bytes = snapshot.data;
        final loading = snapshot.connectionState != ConnectionState.done;
        if (bytes == null) {
          return ColoredBox(
            color: Colors.black12,
            child: loading ? null : const Icon(Icons.broken_image_outlined),
          );
        }
        return Image.memory(bytes, fit: BoxFit.cover, gaplessPlayback: true);
      },
    );
  }

  Widget _buildCheckbox() {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onToggle,
      child: Padding(
        // Phần đệm giúp vùng bấm rộng hơn biểu tượng.
        padding: const EdgeInsets.fromLTRB(16, 6, 6, 16),
        child: Icon(
          widget.isSelected ? Icons.check_circle : Icons.radio_button_unchecked,
          color: widget.isSelected ? AppColors.delete : Colors.white,
          shadows: const [Shadow(blurRadius: 4)],
        ),
      ),
    );
  }

  Widget _buildKeepLabel() {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.isKeeper ? null : widget.onKeep,
      child: Padding(
        // Phần đệm giúp vùng bấm rộng hơn nhãn.
        padding: const EdgeInsets.fromLTRB(8, 16, 16, 8),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: widget.isKeeper ? AppColors.keep : const Color(0x99000000),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            child: Text(
              Strings.keep,
              style: TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
