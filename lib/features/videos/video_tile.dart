import 'package:keepbest/core/videos/video_info.dart';
import 'package:keepbest/data/photo_library.dart';
import 'package:keepbest/features/duplicates/photo_thumbnail.dart';
import 'package:keepbest/ui/strings.dart';
import 'package:material_ui/material_ui.dart';

/// Một dòng clip: chạm để xem trước, [action] nằm ở cuối dòng.
class VideoTile extends StatelessWidget {
  const VideoTile({
    super.key,
    required this.library,
    required this.video,
    required this.isKept,
    required this.isUnchecked,
    required this.onOpen,
    required this.action,
  });

  final ThumbnailSource library;
  final VideoInfo video;
  final bool isKept;
  final bool isUnchecked;
  final VoidCallback onOpen;
  final Widget action;

  @override
  Widget build(BuildContext context) {
    final notes = [
      if (video.isFavorite) Strings.favorite,
      if (isKept) Strings.videosKept,
      if (!video.isLocal)
        Strings.videoInCloud
      else if (isUnchecked)
        Strings.videoUnchecked,
    ];
    return ListTile(
      onTap: onOpen,
      leading: SizedBox.square(
        dimension: 56,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Không xin thumbnail của clip trên đám mây để máy khỏi tải về.
              if (video.isLocal)
                PhotoThumbnail(library: library, photoId: video.id)
              else
                const ColoredBox(color: Colors.black26),
              Icon(
                video.isLocal
                    ? Icons.play_circle_outline
                    : Icons.cloud_outlined,
                color: Colors.white,
                shadows: const [Shadow(blurRadius: 4)],
              ),
            ],
          ),
        ),
      ),
      title: Text(Strings.fileSize(video.fileSize)),
      subtitle: Text(
        [
          '${Strings.videoDuration(video.duration)} · '
              '${Strings.date(video.takenAt)}',
          if (notes.isNotEmpty) notes.join(' · '),
        ].join('\n'),
      ),
      trailing: action,
    );
  }
}
