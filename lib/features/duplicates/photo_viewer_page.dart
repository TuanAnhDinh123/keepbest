import 'dart:typed_data';

import 'package:keepbest/core/grouping/duplicate_selection.dart';
import 'package:keepbest/core/photo_info.dart';
import 'package:keepbest/data/photo_library.dart';
import 'package:keepbest/features/duplicates/duplicates_controller.dart';
import 'package:keepbest/features/duplicates/photo_thumbnail.dart';
import 'package:keepbest/ui/app_colors.dart';
import 'package:keepbest/ui/strings.dart';
import 'package:material_ui/material_ui.dart';

/// Xem các ảnh trong một nhóm hoặc một mục toàn màn hình.
///
/// - Vuốt ngang để so sánh các ảnh.
/// - Chụm hai ngón hoặc chạm hai lần để phóng to; khi đang phóng to thì kéo để
///   xem chi tiết, không chuyển ảnh.
/// - Chọn giữ hoặc xóa ở đây được đồng bộ ngay với danh sách.
class PhotoViewerPage extends StatefulWidget {
  const PhotoViewerPage({
    super.key,
    required this.controller,
    required this.library,
    required this.photos,
    required this.initialIndex,
    required this.buildActions,
    required this.markOf,
  });

  final DuplicatesController controller;
  final PhotoLibrary library;

  /// Các ảnh để vuốt qua lại, theo thứ tự như trong danh sách.
  final List<PhotoInfo> photos;
  final int initialIndex;

  /// Các nút ở cuối màn hình cho ảnh đang xem, `null` nếu không có nút nào.
  final Widget? Function(PhotoInfo photo) buildActions;

  /// Dấu nhỏ trên từng ảnh ở dải ảnh bên dưới, `null` nếu không có dấu.
  final Widget? Function(PhotoInfo photo) markOf;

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

  void _onPageChanged(int index) => setState(() {
    _index = index;
    _zoomed = false;
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final photo = widget.photos[_index];
        return Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black,
            centerTitle: true,
            title: Text(
              Strings.viewerPosition(_index + 1, widget.photos.length),
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
            actions: [
              if (photo.isFavorite)
                const Padding(
                  padding: EdgeInsets.only(right: 16),
                  child: Icon(
                    Icons.favorite,
                    color: AppColors.favorite,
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
            onPageChanged: _onPageChanged,
            itemBuilder: (context, index) => _ZoomablePhoto(
              key: ValueKey(widget.photos[index].id),
              library: widget.library,
              photo: widget.photos[index],
              onZoomChanged: (zoomed) {
                if (index == _index) setState(() => _zoomed = zoomed);
              },
            ),
          ),
          bottomNavigationBar: _buildPanel(photo),
        );
      },
    );
  }

  /// Bảng bo góc bên dưới: thông số ảnh, dải ảnh và các nút.
  Widget _buildPanel(PhotoInfo photo) {
    final actions = widget.buildActions(photo);
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  [
                    '${photo.width} × ${photo.height}',
                    if (photo.fileSize > 0) Strings.fileSize(photo.fileSize),
                    Strings.date(photo.takenAt),
                  ].join('  ·  '),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textMuted,
                  ),
                ),
              ),
              if (widget.photos.length > 1) ...[
                const SizedBox(height: 14),
                _Filmstrip(
                  library: widget.library,
                  photos: widget.photos,
                  index: _index,
                  markOf: widget.markOf,
                  onTap: _pageController.jumpToPage,
                ),
              ],
              if (actions != null) ...[const SizedBox(height: 14), actions],
            ],
          ),
        ),
      ),
    );
  }
}

/// Dải ảnh nhỏ để nhảy nhanh giữa các ảnh, ảnh đang xem luôn ở giữa.
class _Filmstrip extends StatefulWidget {
  const _Filmstrip({
    required this.library,
    required this.photos,
    required this.index,
    required this.markOf,
    required this.onTap,
  });

  final PhotoLibrary library;
  final List<PhotoInfo> photos;
  final int index;
  final Widget? Function(PhotoInfo photo) markOf;
  final ValueChanged<int> onTap;

  @override
  State<_Filmstrip> createState() => _FilmstripState();
}

class _FilmstripState extends State<_Filmstrip> {
  static const _size = 60.0;

  late final _scroll = ScrollController(
    initialScrollOffset: widget.index * _size,
  );

  @override
  void didUpdateWidget(_Filmstrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.index == widget.index) return;
    _scroll.animateTo(
      widget.index * _size,
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
    );
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: _size,
      child: LayoutBuilder(
        // Đệm hai đầu để ảnh đầu và ảnh cuối cũng nằm được ở giữa.
        builder: (context, constraints) => ListView.builder(
          controller: _scroll,
          scrollDirection: Axis.horizontal,
          padding: EdgeInsets.symmetric(
            horizontal: (constraints.maxWidth - _size) / 2,
          ),
          itemExtent: _size,
          itemCount: widget.photos.length,
          itemBuilder: (context, index) => _buildItem(index),
        ),
      ),
    );
  }

  Widget _buildItem(int index) {
    final photo = widget.photos[index];
    final current = index == widget.index;
    final radius = BorderRadius.circular(12);
    return Semantics(
      button: true,
      selected: current,
      label: Strings.viewerPosition(index + 1, widget.photos.length),
      child: GestureDetector(
        onTap: () => widget.onTap(index),
        child: AnimatedPadding(
          duration: const Duration(milliseconds: 200),
          padding: EdgeInsets.all(current ? 2 : 6),
          child: Stack(
            fit: StackFit.expand,
            children: [
              ClipRRect(
                borderRadius: radius,
                child: PhotoThumbnail(
                  key: ValueKey(photo.id),
                  library: widget.library,
                  photoId: photo.id,
                ),
              ),
              if (current)
                DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: radius,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                ),
              if (widget.markOf(photo) case final mark?)
                Positioned(right: 3, bottom: 3, child: mark),
            ],
          ),
        ),
      ),
    );
  }
}

/// Công tắc giữ hoặc xóa cho một ảnh trong nhóm trùng.
class GroupPhotoActions extends StatelessWidget {
  const GroupPhotoActions({
    super.key,
    required this.controller,
    required this.group,
    required this.photo,
  });

  final DuplicatesController controller;
  final DuplicateGroup group;
  final PhotoInfo photo;

  @override
  Widget build(BuildContext context) {
    final isSelected = controller.isSelected(group, photo);
    void toggle() => controller.toggle(group, photo);
    return DecoratedBox(
      decoration: const ShapeDecoration(
        color: AppColors.card,
        shape: StadiumBorder(),
      ),
      child: Padding(
        padding: const EdgeInsets.all(5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildHalf(
              icon: Icons.check,
              tooltip: isSelected ? Strings.keepThis : Strings.keeping,
              active: !isSelected,
              color: AppColors.keep,
              onColor: AppColors.onKeep,
              onPressed: toggle,
            ),
            const SizedBox(width: 4),
            _buildHalf(
              icon: Icons.delete_outline,
              tooltip: isSelected ? Strings.markedDelete : Strings.markDelete,
              active: isSelected,
              color: AppColors.delete,
              onColor: AppColors.onDelete,
              onPressed: toggle,
            ),
          ],
        ),
      ),
    );
  }

  /// Nửa đang chọn thì tô màu và không bấm được nữa.
  Widget _buildHalf({
    required IconData icon,
    required String tooltip,
    required bool active,
    required Color color,
    required Color onColor,
    required VoidCallback onPressed,
  }) {
    return IconButton(
      onPressed: active || controller.working ? null : onPressed,
      tooltip: tooltip,
      isSelected: active,
      style: IconButton.styleFrom(
        fixedSize: const Size(96, 52),
        shape: const StadiumBorder(),
        foregroundColor: color,
        backgroundColor: active ? color : Colors.transparent,
        disabledForegroundColor: active ? onColor : null,
        disabledBackgroundColor: active ? color : Colors.transparent,
      ),
      icon: Icon(icon, size: 26),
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
                        ? const CircularProgressIndicator(strokeWidth: 2)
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
