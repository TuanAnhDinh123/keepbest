import 'package:keepbest/core/transfer/pc_share.dart';
import 'package:keepbest/core/videos/video_info.dart';
import 'package:keepbest/data/video_library.dart';
import 'package:keepbest/features/transfer/pc_services.dart';
import 'package:keepbest/features/transfer/pc_settings_page.dart';
import 'package:keepbest/features/transfer/transfer_controller.dart';
import 'package:keepbest/ui/app_colors.dart';
import 'package:keepbest/ui/strings.dart';
import 'package:material_ui/material_ui.dart';

/// Chép clip sang PC rồi báo kết quả. Trả về id các clip người dùng muốn xóa
/// trên điện thoại, chỉ gồm clip đã kiểm tra khớp; `null` nếu không xóa.
class TransferPage extends StatefulWidget {
  const TransferPage({
    super.key,
    required this.services,
    required this.library,
    required this.share,
    required this.videos,
  });

  final PcServices services;
  final VideoLibrary library;
  final PcShare share;
  final List<VideoInfo> videos;

  @override
  State<TransferPage> createState() => _TransferPageState();
}

class _TransferPageState extends State<TransferPage> {
  late TransferController _controller = _begin(widget.share);

  TransferController _begin(PcShare share) =>
      TransferController(widget.services, widget.library, share, widget.videos)
        ..start();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _editSettings() async {
    final share = await Navigator.of(context).push(
      MaterialPageRoute<PcShare>(
        builder: (context) => PcSettingsPage(services: widget.services),
      ),
    );
    if (share != null && mounted) _restart(share);
  }

  /// Clip đã chép xong ở lượt trước sẽ được nhận ra và không chép lại.
  void _restart(PcShare share) {
    final old = _controller;
    setState(() => _controller = _begin(share));
    old.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _controller,
    builder: (context, _) => PopScope(
      canPop: !_controller.running,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _controller.stop();
      },
      child: Scaffold(
        appBar: AppBar(title: const Text(Strings.sendToPc)),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: _controller.running ? _buildRunning() : _buildResult(),
            ),
          ),
        ),
      ),
    ),
  );

  List<Widget> _buildRunning() {
    final progress = _controller.progress;
    return [
      if (progress == null) ...[
        const Text(Strings.transferPreparing),
        const SizedBox(height: 16),
        const LinearProgressIndicator(),
      ] else ...[
        Text(
          Strings.transferClip(_controller.position, widget.videos.length),
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 8),
        Text(
          progress.verifying
              ? Strings.transferVerifying
              : Strings.transferCopying,
        ),
        const SizedBox(height: 16),
        LinearProgressIndicator(
          value: progress.total == 0 ? null : progress.done / progress.total,
        ),
        const SizedBox(height: 8),
        Text(Strings.transferBytes(progress.done, progress.total)),
      ],
      const SizedBox(height: 24),
      const Text(Strings.transferKeepOpen),
      const SizedBox(height: 24),
      OutlinedButton(
        onPressed: _controller.stopping ? null : _controller.stop,
        child: Text(_controller.stopping ? Strings.stopping : Strings.stop),
      ),
    ];
  }

  List<Widget> _buildResult() {
    final copied = _controller.copied;
    const gap = SizedBox(height: 16);
    return [
      Text(
        Strings.transferDone(copied.length, totalVideoBytes(copied)),
        style: Theme.of(context).textTheme.titleMedium,
      ),
      if (_controller.notCopiedCount > 0) ...[
        gap,
        Text(Strings.transferNotCopied(_controller.notCopiedCount)),
        for (final error in _controller.errors) ...[
          const SizedBox(height: 8),
          Text(
            transferErrorText(error),
            style: const TextStyle(color: AppColors.delete),
          ),
        ],
        gap,
        OutlinedButton(
          onPressed: () => _restart(_controller.share),
          child: const Text(Strings.retry),
        ),
        TextButton(
          onPressed: _editSettings,
          child: const Text(Strings.editPcSettings),
        ),
      ],
      if (copied.isNotEmpty) ...[
        gap,
        if (!_controller.hasLocation) ...[
          const Text(
            Strings.transferLostLocation,
            style: TextStyle(color: AppColors.delete),
          ),
          gap,
        ],
        const Text(Strings.transferOnlyCopy),
        gap,
        FilledButton.icon(
          onPressed: () =>
              Navigator.of(context).pop({for (final video in copied) video.id}),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.delete,
            foregroundColor: AppColors.onDelete,
          ),
          icon: const Icon(Icons.delete_outline),
          label: Text(Strings.deleteCopied(copied.length)),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(Strings.keepOnPhone),
        ),
      ],
    ];
  }
}
