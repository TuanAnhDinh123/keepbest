import 'dart:math' as math;

import 'package:keepbest/core/grouping/duplicate_selection.dart';
import 'package:keepbest/core/layout/photo_layout.dart';
import 'package:keepbest/core/photo_info.dart';
import 'package:keepbest/data/photo_library.dart';
import 'package:keepbest/features/duplicates/duplicates_controller.dart';
import 'package:keepbest/features/duplicates/photo_tile.dart';
import 'package:keepbest/ui/app_colors.dart';
import 'package:keepbest/ui/strings.dart';
import 'package:material_ui/material_ui.dart';

/// Một nhóm ảnh giống nhau, gói trong một thẻ cùng các nút của riêng nhóm đó.
class DuplicateGroupCard extends StatelessWidget {
  const DuplicateGroupCard({
    super.key,
    required this.controller,
    required this.library,
    required this.group,
    required this.onOpen,
    required this.onKeepAll,
    required this.onDelete,
  });

  final DuplicatesController controller;
  final PhotoLibrary library;
  final DuplicateGroup group;
  final void Function(int index) onOpen;
  final VoidCallback onKeepAll;
  final VoidCallback onDelete;

  static const _gap = 6.0;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildPhotos(context),
            if (controller.isAllSelected(group))
              const Padding(
                padding: EdgeInsets.fromLTRB(4, 10, 4, 0),
                child: Text(
                  Strings.nothingKept,
                  style: TextStyle(
                    color: AppColors.delete,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            const SizedBox(height: 10),
            _buildActions(),
          ],
        ),
      ),
    );
  }

  /// Tấm nên giữ là ảnh lớn. Bố cục không đổi khi người dùng chọn giữ hay xóa,
  /// để ảnh không nhảy chỗ lúc đang chạm.
  Widget _buildPhotos(BuildContext context) {
    final photos = group.photos;
    final hero = photos.indexWhere((photo) => photo.id == group.suggested.id);
    final screenHeight = MediaQuery.sizeOf(context).height;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final layout = layoutGroup(
          [for (final photo in photos) photo.ratio],
          hero: hero,
          width: width,
          gap: _gap,
          // Cả nhóm phải nhìn được trên một màn hình, kể cả khi xoay ngang máy.
          maxHeight: math.min(width * 1.35, screenHeight * 0.7),
        );
        return SizedBox(
          height: layout.height,
          child: Stack(
            children: [
              for (final (index, photo) in photos.indexed)
                Positioned(
                  key: ValueKey(photo.id),
                  left: layout.boxes[index].left,
                  top: layout.boxes[index].top,
                  width: layout.boxes[index].width,
                  height: layout.boxes[index].height,
                  child: PhotoTile(
                    library: library,
                    photo: photo,
                    isLarge: index == hero,
                    isSelected: controller.isSelected(group, photo),
                    isSuggested: index == hero,
                    isNew: controller.isNew(group, photo),
                    wasKept: controller.wasKept(photo),
                    onOpen: () => onOpen(index),
                    onToggle: () => controller.toggle(group, photo),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildActions() {
    final selected = controller.selectedIn(group);
    final busy = controller.busy;
    return Row(
      children: [
        IconButton.filled(
          onPressed: busy ? null : onKeepAll,
          tooltip: Strings.keepAll,
          style: _iconStyle(AppColors.keep),
          icon: const Icon(Icons.done_all),
        ),
        const SizedBox(width: 8),
        IconButton.filled(
          onPressed: busy ? null : () => controller.selectAll(group),
          tooltip: Strings.selectAll,
          style: _iconStyle(AppColors.delete),
          icon: const Icon(Icons.delete_sweep_outlined),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Tooltip(
            message: Strings.deleteGroupButton(selected.length),
            child: FilledButton(
              onPressed: selected.isEmpty || busy ? null : onDelete,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.delete,
                foregroundColor: AppColors.onDelete,
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
              child: FittedBox(
                child: Row(
                  children: [
                    const Icon(Icons.delete_outline, size: 20),
                    const SizedBox(width: 6),
                    Text(
                      Strings.photosAndSize(
                        selected.length,
                        totalBytes(selected),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  static ButtonStyle _iconStyle(Color color) => IconButton.styleFrom(
    backgroundColor: AppColors.cardHigh,
    foregroundColor: color,
    minimumSize: const Size(48, 48),
  );
}
