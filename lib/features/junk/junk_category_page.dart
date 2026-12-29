import 'package:keepbest/core/junk/junk_photos.dart';
import 'package:keepbest/core/photo_info.dart';
import 'package:keepbest/data/photo_library.dart';
import 'package:keepbest/features/duplicates/delete_message.dart';
import 'package:keepbest/features/duplicates/duplicates_controller.dart';
import 'package:keepbest/features/duplicates/photo_tile.dart';
import 'package:keepbest/features/duplicates/photo_viewer_page.dart';
import 'package:keepbest/features/junk/junk_page.dart';
import 'package:keepbest/features/junk/selectable_photo_grid.dart';
import 'package:keepbest/ui/app_colors.dart';
import 'package:keepbest/ui/strings.dart';
import 'package:material_ui/material_ui.dart';

/// Lưới ảnh của một mục: chọn ảnh rồi giữ lại hoặc xóa.
class JunkCategoryPage extends StatefulWidget {
  const JunkCategoryPage({
    super.key,
    required this.controller,
    required this.library,
    required this.category,
  });

  final DuplicatesController controller;
  final PhotoLibrary library;
  final JunkCategory category;

  @override
  State<JunkCategoryPage> createState() => _JunkCategoryPageState();
}

class _JunkCategoryPageState extends State<JunkCategoryPage> {
  DuplicatesController get _controller => widget.controller;

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _keep() async {
    final count = _controller.junkSelectedIn(widget.category).length;
    final saved = await _controller.keepSelectedJunk(widget.category);
    if (!mounted) return;
    _showMessage(
      saved ? Strings.keptSelected(count) : Strings.keepSelectedFailed,
    );
  }

  Future<void> _delete() async {
    final outcome = await _controller.deleteSelectedJunk(widget.category);
    if (mounted) _showMessage(deleteMessage(outcome));
  }

  void _openViewer(List<PhotoInfo> photos, int index) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => PhotoViewerPage(
          controller: _controller,
          library: widget.library,
          photos: photos,
          initialIndex: index,
          buildActions: _buildViewerAction,
          markOf: (photo) => _controller.isJunkSelected(photo)
              ? const PhotoBadge.delete(size: 18)
              : null,
        ),
      ),
    );
  }

  Widget _buildViewerAction(PhotoInfo photo) {
    final selected = _controller.isJunkSelected(photo);
    return IconButton.filled(
      onPressed: _controller.working
          ? null
          : () => _controller.toggleJunk(photo),
      tooltip: selected ? Strings.selected : Strings.select,
      style: IconButton.styleFrom(
        fixedSize: const Size(96, 52),
        shape: const StadiumBorder(),
        backgroundColor: selected ? AppColors.delete : AppColors.card,
        foregroundColor: selected ? AppColors.onDelete : AppColors.text,
      ),
      icon: Icon(selected ? Icons.check_circle : Icons.radio_button_unchecked),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final photos = _controller.junkIn(widget.category);
        final selected = _controller.junkSelectedIn(widget.category);
        final allSelected = selected.length == photos.length;
        return Scaffold(
          appBar: AppBar(
            title: Text(JunkPage.title(widget.category)),
            actions: [
              if (photos.isNotEmpty)
                TextButton(
                  onPressed: _controller.working
                      ? null
                      : () => _controller.setAllJunkSelected(
                          widget.category,
                          selected: !allSelected,
                        ),
                  child: Text(
                    allSelected ? Strings.deselectAll : Strings.selectAllPhotos,
                  ),
                ),
            ],
          ),
          body: photos.isEmpty
              ? const Center(child: Text(Strings.junkEmpty))
              : Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Text(
                        '${Strings.photosAndSize(photos.length, totalBytes(photos))}\n'
                        '${Strings.junkHint}',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                    Expanded(
                      child: SelectablePhotoGrid(
                        library: widget.library,
                        photoIds: [for (final photo in photos) photo.id],
                        ratios: [for (final photo in photos) photo.ratio],
                        isSelected: (index) =>
                            _controller.isJunkSelected(photos[index]),
                        onToggle: (index) =>
                            _controller.toggleJunk(photos[index]),
                        onOpen: (index) => _openViewer(photos, index),
                      ),
                    ),
                  ],
                ),
          bottomNavigationBar: photos.isEmpty ? null : _buildBar(selected),
        );
      },
    );
  }

  Widget _buildBar(List<PhotoInfo> selected) {
    final enabled = selected.isNotEmpty && !_controller.busy;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              selected.isEmpty
                  ? Strings.noneSelected
                  : Strings.selectedSummary(
                      selected.length,
                      totalBytes(selected),
                    ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: enabled ? _keep : null,
                    icon: const Icon(Icons.bookmark_outline),
                    label: const Text(Strings.keepSelected),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: enabled ? _delete : null,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.delete,
                      foregroundColor: AppColors.onDelete,
                    ),
                    icon: const Icon(Icons.delete_outline),
                    label: const Text(Strings.delete),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
