import 'dart:io';

import 'package:keepbest/core/videos/video_info.dart';
import 'package:keepbest/data/video_library.dart';
import 'package:keepbest/ui/strings.dart';
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

/// Phát xem trước một clip đang có trên máy.
class VideoPreviewPage extends StatefulWidget {
  const VideoPreviewPage({
    super.key,
    required this.library,
    required this.video,
  });

  final VideoLibrary library;
  final VideoInfo video;

  @override
  State<VideoPreviewPage> createState() => _VideoPreviewPageState();
}

class _VideoPreviewPageState extends State<VideoPreviewPage> {
  VideoPlayerController? _player;
  String? _message;
  bool _holdsFile = false;

  @override
  void initState() {
    super.initState();
    _open();
  }

  Future<void> _open() async {
    if (!widget.video.isLocal) {
      _message = Strings.videoCloudNoPreview;
      return;
    }
    VideoPlayerController? player;
    try {
      final uri = await widget.library.playableUri(widget.video.id);
      if (uri == null) throw StateError('Không có file trên máy');
      if (!mounted) {
        widget.library.releasePlayable(widget.video.id);
        return;
      }
      _holdsFile = true;
      player = uri.isScheme('content')
          ? VideoPlayerController.contentUri(uri)
          : VideoPlayerController.file(File.fromUri(uri));
      await player.initialize();
      if (!mounted) return await player.dispose();
      setState(() => _player = player);
      await player.play();
    } catch (error) {
      debugPrint('Không phát được clip ${widget.video.id}: $error');
      if (_player == null) await player?.dispose();
      if (mounted) setState(() => _message = Strings.videoPlayFailed);
    }
  }

  @override
  void dispose() {
    _player?.dispose();
    if (_holdsFile) widget.library.releasePlayable(widget.video.id);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final video = widget.video;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(
          '${Strings.date(video.takenAt)} · ${Strings.fileSize(video.fileSize)}',
        ),
      ),
      body: SafeArea(child: _buildBody()),
    );
  }

  Widget _buildBody() {
    if (_message case final message?) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white),
          ),
        ),
      );
    }
    final player = _player;
    if (player == null) return const Center(child: CircularProgressIndicator());
    return Column(
      children: [
        Expanded(
          child: Center(
            child: AspectRatio(
              aspectRatio: player.value.aspectRatio,
              child: VideoPlayer(player),
            ),
          ),
        ),
        ValueListenableBuilder(
          valueListenable: player,
          builder: (context, value, _) => Row(
            children: [
              IconButton(
                color: Colors.white,
                tooltip: value.isPlaying ? Strings.pause : Strings.play,
                onPressed: value.isPlaying ? player.pause : player.play,
                icon: Icon(value.isPlaying ? Icons.pause : Icons.play_arrow),
              ),
              Expanded(
                child: VideoProgressIndicator(player, allowScrubbing: true),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  Strings.videoDuration(value.duration),
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
