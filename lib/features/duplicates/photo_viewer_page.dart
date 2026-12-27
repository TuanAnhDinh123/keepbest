import 'dart:typed_data';

import 'package:keepbest/core/grouping/duplicate_selection.dart';
import 'package:keepbest/core/photo_info.dart';
import 'package:keepbest/data/photo_library.dart';
import 'package:keepbest/features/duplicates/duplicates_controller.dart';
import 'package:keepbest/ui/app_colors.dart';
import 'package:keepbest/ui/strings.dart';
import 'package:material_ui/material_ui.dart';

/// Xem các ảnh trong một nhóm toàn màn hình.
///
/// - Vuốt ngang để so sánh các ảnh trong nhóm.
/// - Chụm hai ngón hoặc chạm hai lần để phóng to; khi đang phóng to thì kéo để
///   xem chi tiết, không chuyển ảnh.
/// - Chọn giữ hoặc xóa ở đây được đồng bộ ngay với danh sách nhóm.
class PhotoViewerPage extends StatefulWidget {
  const PhotoViewerPage({
    super.key,
    required this.controller,
    required this.library,
    required this.photos,
    required this.initialIndex,
  });

  final DuplicatesController controller;
  final PhotoLibrary library;

  /// Các ảnh trong nhóm, theo thứ tự như trong danh sách.
  final List<PhotoInfo> photos;
  final int initialIndex;

  @override
  State<PhotoViewerPage> createState() => _PhotoViewerPageState();
}

class _PhotoViewerPageState extends State<PhotoViewerPage> {
  late final _pageController = PageController(initialPage: widget.initialIndex);
  late int _index = widget.initialIndex;
  bool _zoomed = false;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final photo = widget.photos[_index];
        // Đổi tấm giữ tạo ra nhóm mới, nên luôn tìm lại nhóm hiện tại.
        final group = widget.controller.groupOf(photo.id);
        return Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black,
            foregroundColor: Colors.white,
            title: Text(
              Strings.viewerPosition(_index + 1, widget.photos.length),
            ),
            actions: [
              if (photo.isFavorite)
                const Padding(
                  padding: EdgeInsets.only(right: 16),
                  child: Icon(
                    Icons.favorite,
                    color: Colors.pinkAccent,
                    semanticLabel: Strings.favorite,
                  ),
                ),
            ],
          ),
          body: PageView.builder(
            controller: _pageController,
            // Đang phóng to thì khóa vuốt, để kéo ngang là kéo ảnh.
            physics: _zoomed
                ? const NeverScrollableScrollPhysics()
                : const PageScrollPhysics(),
            itemCount: widget.photos.length,
            onPageChanged: (index) => setState(() {
              _index = index;
              _zoomed = false;
            }),
            itemBuilder: (context, index) => _ZoomablePhoto(
              key: ValueKey(widget.photos[index].id),
              library: widget.library,
              photo: widget.photos[index],
              onZoomChanged: (zoomed) {
                if (index == _index) setState(() => _zoomed = zoomed);
              },
            ),
          ),
          bottomNavigationBar: group == null
              ? null
              : _buildActions(group, photo),
        );
      },
    );
  }

  Widget _buildActions(DuplicateGroup group, PhotoInfo photo) {
    final controller = widget.controller;
    final isKeeper = photo.id == group.keeper.id;
    final isSelected = controller.isSelected(group, photo);
    final busy = controller.deleting;
    return ColoredBox(
      color: Colors.black,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: isKeeper || busy
                      ? null
                      : () => controller.setKeeper(group, photo),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.keep,
                    foregroundColor: Colors.white,
                    // Tấm đang giữ vẫn hiện màu xanh dù nút không bấm được.
                    disabledBackgroundColor: isKeeper ? AppColors.keep : null,
                    disabledForegroundColor: isKeeper ? Colors.white : null,
                  ),
                  icon: Icon(isKeeper ? Icons.check : Icons.bookmark_outline),
                  label: Text(isKeeper ? Strings.keeping : Strings.keepThis),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: isKeeper || busy
                      ? null
                      : () => controller.toggle(group, photo),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: isSelected
                        ? AppColors.delete
                        : Colors.white,
                    side: BorderSide(
                      color: isSelected ? AppColors.delete : Colors.white54,
                    ),
                  ),
                  icon: Icon(
                    isSelected
                        ? Icons.check_circle
                        : Icons.radio_button_unchecked,
                  ),
                  label: Text(
                    isSelected ? Strings.markedDelete : Strings.markDelete,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Một ảnh phóng to được. Hiện thumbnail trong lúc tải ảnh độ phân giải cao.
class _ZoomablePhoto extends StatefulWidget {
  const _ZoomablePhoto({
    super.key,
    required this.library,
    required this.photo,
    required this.onZoomChanged,
  });

  final PhotoLibrary library;
  final PhotoInfo photo;
  final ValueChanged<bool> onZoomChanged;

  @override
  State<_ZoomablePhoto> createState() => _ZoomablePhotoState();
}

class _ZoomablePhotoState extends State<_ZoomablePhoto> {
  static const _maxScale = 8.0;
  static const _doubleTapScale = 3.0;

  final _transform = TransformationController();
  late final Future<Uint8List?> _fullImage = widget.library.loadFullImage(
    widget.photo.id,
  );
  late final Future<Uint8List?> _thumbnail = widget.library.loadThumbnail(
    widget.photo.id,
  );
  bool _zoomed = false;
  Offset _doubleTapPosition = Offset.zero;

  @override
  void initState() {
    super.initState();
    _transform.addListener(_onTransformChanged);
  }

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  void _onTransformChanged() {
    final zoomed = _transform.value.getMaxScaleOnAxis() > 1.01;
    if (zoomed == _zoomed) return;
    _zoomed = zoomed;
    widget.onZoomChanged(zoomed);
  }

  /// Chạm hai lần: phóng to quanh điểm chạm, hoặc trở về kích thước ban đầu.
  void _toggleZoom() {
    if (_zoomed) {
      _transform.value = Matrix4.identity();
      return;
    }
    const scale = _doubleTapScale;
    final point = _doubleTapPosition;
    _transform.value = Matrix4.diagonal3Values(scale, scale, 1)
      ..setTranslationRaw(-point.dx * (scale - 1), -point.dy * (scale - 1), 0);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onDoubleTapDown: (details) => _doubleTapPosition = details.localPosition,
      onDoubleTap: _toggleZoom,
      child: InteractiveViewer(
        transformationController: _transform,
        maxScale: _maxScale,
        child: SizedBox.expand(
          child: FutureBuilder<Uint8List?>(
            future: _fullImage,
            builder: (context, snapshot) {
              final bytes = snapshot.data;
              if (bytes != null) {
                return Image.memory(
                  bytes,
                  fit: BoxFit.contain,
                  gaplessPlayback: true,
                  errorBuilder: (context, error, stack) => _buildFailed(),
                );
              }
              final loading = snapshot.connectionState != ConnectionState.done;
              return Stack(
                fit: StackFit.expand,
                children: [
                  _buildThumbnail(),
                  Center(
                    child: loading
                        ? const CircularProgressIndicator()
                        : _buildFailed(),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildThumbnail() {
    return FutureBuilder<Uint8List?>(
      future: _thumbnail,
      builder: (context, snapshot) {
        final bytes = snapshot.data;
        if (bytes == null) return const SizedBox.shrink();
        return Image.memory(bytes, fit: BoxFit.contain, gaplessPlayback: true);
      },
    );
  }

  Widget _buildFailed() {
    return const Center(
      child: Text(
        Strings.imageLoadFailed,
        style: TextStyle(color: Colors.white70),
      ),
    );
  }
}
