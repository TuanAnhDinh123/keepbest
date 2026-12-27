import 'dart:typed_data';

import 'package:keepbest/data/photo_library.dart';
import 'package:material_ui/material_ui.dart';

/// Thumbnail của một ảnh hoặc clip. Ảnh không còn trên máy thì hiện biểu tượng ảnh hỏng.
class PhotoThumbnail extends StatefulWidget {
  const PhotoThumbnail({
    super.key,
    required this.library,
    required this.photoId,
  });

  final ThumbnailSource library;
  final String photoId;

  @override
  State<PhotoThumbnail> createState() => _PhotoThumbnailState();
}

class _PhotoThumbnailState extends State<PhotoThumbnail> {
  late final Future<Uint8List?> _thumbnail = widget.library.loadThumbnail(
    widget.photoId,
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
            color: Colors.black12,
            child: loading ? null : const Icon(Icons.broken_image_outlined),
          );
        }
        return Image.memory(bytes, fit: BoxFit.cover, gaplessPlayback: true);
      },
    );
  }
}
