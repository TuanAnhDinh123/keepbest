import 'package:keepbest/core/layout/photo_layout.dart';
import 'package:keepbest/data/photo_library.dart';
import 'package:keepbest/features/duplicates/photo_thumbnail.dart';
import 'package:keepbest/features/duplicates/photo_tile.dart';
import 'package:keepbest/ui/strings.dart';
import 'package:material_ui/material_ui.dart';

/// Các ảnh chọn được từng tấm, ngang dọc xen kẽ và lấp kín từng hàng.
class SelectablePhotoGrid extends StatelessWidget {
  const SelectablePhotoGrid({
    super.key,
    required this.library,
    required this.photoIds,
    required this.isSelected,
    required this.onToggle,
    this.ratios,
    this.onOpen,
  });

  final PhotoLibrary library;
  final List<String> photoIds;

  /// Tỉ lệ rộng / cao của từng ảnh, `null` thì hiện ô vuông.
  final List<double>? ratios;
  final bool Function(int index) isSelected;
  final void Function(int index) onToggle;

  /// Xem lớn, `null` thì không có kính lúp.
  final void Function(int index)? onOpen;

  static const _padding = 12.0;
  static const _gap = 6.0;

  /// Cỡ trung bình của một ô ảnh.
  static const _tileSize = 140.0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final rows = layoutRows(
          ratios ?? List.filled(photoIds.length, 1),
          width: constraints.maxWidth - 2 * _padding,
          gap: _gap,
          tileSize: _tileSize,
        );
        return ListView.builder(
          padding: const EdgeInsets.all(_padding),
          itemCount: rows.length,
          itemBuilder: (context, index) => _buildRow(rows[index]),
        );
      },
    );
  }

  Widget _buildRow(PhotoRow row) {
    return Padding(
      padding: const EdgeInsets.only(bottom: _gap),
      child: SizedBox(
        height: row.height,
        child: Row(
          spacing: _gap,
          children: [
            for (final (offset, width) in row.widths.indexed)
              SizedBox(width: width, child: _buildTile(row.start + offset)),
          ],
        ),
      ),
    );
  }

  Widget _buildTile(int index) {
    return SelectablePhotoTile(
      key: ValueKey(photoIds[index]),
      library: library,
      photoId: photoIds[index],
      isSelected: isSelected(index),
      onToggle: () => onToggle(index),
      onOpen: onOpen == null ? null : () => onOpen!(index),
    );
  }
}

/// Một ô ảnh: chạm để chọn hoặc bỏ chọn, chạm kính lúp để xem lớn.
class SelectablePhotoTile extends StatelessWidget {
  const SelectablePhotoTile({
    super.key,
    required this.library,
    required this.photoId,
    required this.isSelected,
    required this.onToggle,
    this.onOpen,
  });

  final PhotoLibrary library;
  final String photoId;
  final bool isSelected;
  final VoidCallback onToggle;
  final VoidCallback? onOpen;

  static const _radius = BorderRadius.all(Radius.circular(14));

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return GestureDetector(
      onTap: onToggle,
      child: ClipRRect(
        borderRadius: _radius,
        child: Stack(
          fit: StackFit.expand,
          children: [
            PhotoThumbnail(library: library, photoId: photoId),
            if (isSelected)
              DecoratedBox(
                decoration: BoxDecoration(
                  color: const Color(0x55000000),
                  borderRadius: _radius,
                  border: Border.all(color: color, width: 3),
                ),
              ),
            Positioned(
              left: 6,
              bottom: 6,
              child: Icon(
                isSelected ? Icons.check_circle : Icons.radio_button_unchecked,
                color: Colors.white,
                semanticLabel: isSelected ? Strings.selected : Strings.select,
                shadows: const [Shadow(blurRadius: 4)],
              ),
            ),
            if (onOpen case final onOpen?)
              Positioned(
                top: 0,
                right: 0,
                child: ViewLargeButton(onOpen: onOpen),
              ),
          ],
        ),
      ),
    );
  }
}
