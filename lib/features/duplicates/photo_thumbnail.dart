import 'dart:typed_data';

import 'package:keepbest/data/photo_library.dart';
import 'package:keepbest/ui/app_colors.dart';
import 'package:material_ui/material_ui.dart';

/// Thumbnail của một ảnh hoặc clip. Ảnh không còn trên máy thì hiện biểu tượng ảnh hỏng.
class PhotoThumbnail extends StatefulWidget {
  const PhotoThumbnail({
    super.key,
    required this.library,
    required this.photoId,
    this.large = false,
  });

  final ThumbnailSource library;
  final String photoId;

  /// Lấy bản nét hơn, cho ảnh hiện to.
  final bool large;

  @override
  State<PhotoThumbnail> createState() => _PhotoThumbnailState();
}

class _PhotoThumbnailState extends State<PhotoThumbnail> {
  late final Future<Uint8List?> _thumbnail = widget.library.loadThumbnail(
    widget.photoId,
    large: widget.large,
  );

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List?>(
      future: _thumbnail,
      builder: (context, snapshot) {
        final bytes = snapshot.data;
        final loading = snapshot.connectionState != ConnectionState.done;
        if (bytes == null) {
          return ColoredBox(
            color: AppColors.cardHigh,
            child: loading ? null : const Icon(Icons.broken_image_outlined),
          );
        }
        return Image.memory(bytes, fit: BoxFit.cover, gaplessPlayback: true);
      },
    );
  }
}
