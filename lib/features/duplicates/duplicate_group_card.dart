import 'package:keepbest/core/grouping/duplicate_selection.dart';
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

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GridView.count(
              crossAxisCount: group.photos.length == 2 ? 2 : 3,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                for (final (index, photo) in group.photos.indexed)
                  PhotoTile(
                    key: ValueKey(photo.id),
                    library: library,
                    photo: photo,
                    isSelected: controller.isSelected(group, photo),
                    isSuggested: photo.id == group.suggested.id,
                    isNew: controller.isNew(group, photo),
                    wasKept: controller.wasKept(photo),
                    onOpen: () => onOpen(index),
                    onToggle: () => controller.toggle(group, photo),
                  ),
              ],
            ),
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
