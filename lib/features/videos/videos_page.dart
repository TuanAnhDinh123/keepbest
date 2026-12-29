import 'package:keepbest/core/transfer/pc_share.dart';
import 'package:keepbest/core/videos/video_info.dart';
import 'package:keepbest/core/videos/video_suggestions.dart';
import 'package:keepbest/data/analysis_cache.dart';
import 'package:keepbest/data/resolved_store.dart';
import 'package:keepbest/data/video_library.dart';
import 'package:keepbest/features/duplicates/duplicates_controller.dart'
    show DeleteResult;
import 'package:keepbest/features/transfer/pc_services.dart';
import 'package:keepbest/features/transfer/pc_settings_page.dart';
import 'package:keepbest/features/transfer/transfer_page.dart';
import 'package:keepbest/features/videos/video_preview_page.dart';
import 'package:keepbest/features/videos/video_tile.dart';
import 'package:keepbest/features/videos/videos_controller.dart';
import 'package:keepbest/ui/app_colors.dart';
import 'package:keepbest/ui/strings.dart';
import 'package:material_ui/material_ui.dart';

/// Clip nặng nhất, clip trùng, clip quá ngắn và clip đã giữ. Lựa chọn dùng
/// chung cho mọi thẻ.
class VideosPage extends StatefulWidget {
  const VideosPage({
    super.key,
    required this.library,
    required this.cache,
    required this.keptStore,
    this.pcServices,
  });

  final VideoLibrary library;
  final VideoCache cache;
  final KeptVideoStore keptStore;

  /// `null` thì không có nút chuyển sang PC.
  final PcServices? pcServices;

  @override
  State<VideosPage> createState() => _VideosPageState();
}

class _VideosPageState extends State<VideosPage> {
  late final _controller = VideosController(
    widget.library,
    widget.cache,
    widget.keptStore,
  );

  @override
  void initState() {
    super.initState();
    _controller.load();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _chooseMore() async {
    await widget.library.chooseMore();
    if (mounted) await _controller.load();
  }

  void _openPreview(VideoInfo video) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) =>
            VideoPreviewPage(library: widget.library, video: video),
      ),
    );
  }

  Future<void> _keep() async {
    final count = _controller.selectedVideos.length;
    final saved = await _controller.keepSelected();
    if (!mounted) return;
    _showMessage(
      saved ? Strings.videosKeptDone(count) : Strings.keepSelectedFailed,
    );
  }

  Future<void> _forgetKept(VideoInfo video) async {
    final done = await _controller.forgetKept(video);
    if (mounted && !done) _showMessage(Strings.keepSelectedFailed);
  }

  /// Cảnh báo nếu đang chọn hết mọi bản của một clip trùng. Hộp thoại xác nhận
  /// của hệ thống vẫn hiện sau bước này.
  Future<bool> _confirmNoCopyLeft() async {
    final emptied = _controller.fullySelected;
    if (emptied.isEmpty) return true;
    final videos = emptied.expand((copies) => copies);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.warning_amber, color: AppColors.delete),
        title: const Text(Strings.deleteCopiesTitle),
        content: Text(
          Strings.deleteCopiesWarning(
            emptied.length,
            videos.where((video) => video.isFavorite).length,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text(Strings.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.delete),
            child: const Text(Strings.deleteAllConfirm),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  Future<void> _delete() async {
    final confirmed = await _confirmNoCopyLeft();
    if (!mounted) return;
    if (!confirmed) return _showMessage(Strings.videosDeleteCancelled);
    final outcome = await _controller.deleteSelected();
    if (mounted) _showOutcome(outcome);
  }

  Future<PcShare?> _openPcSettings(PcServices services) =>
      Navigator.of(context).push(
        MaterialPageRoute<PcShare>(
          builder: (context) => PcSettingsPage(services: services),
        ),
      );

  /// Chép các clip đang chọn sang PC. Chỉ khi người dùng bấm xóa ở màn hình kết
  /// quả thì mới xóa những clip đã kiểm tra khớp, và hệ thống vẫn hỏi lại.
  Future<void> _sendToPc(PcServices services) async {
    if (!await widget.library.supportsTrash()) {
      if (mounted) _showMessage(Strings.pcUnsupported);
      return;
    }
    var share = await services.store.load();
    if (!mounted) return;
    share ??= await _openPcSettings(services);
    if (share == null || !mounted) return;
    final target = share;
    final copiedIds = await Navigator.of(context).push(
      MaterialPageRoute<Set<String>>(
        builder: (context) => TransferPage(
          services: services,
          library: widget.library,
          share: target,
          videos: _controller.selectedVideos,
        ),
      ),
    );
    if (copiedIds == null || copiedIds.isEmpty || !mounted) return;
    final outcome = await _controller.deleteCopied(copiedIds);
    if (mounted) _showOutcome(outcome);
  }

  void _showOutcome(VideoDeleteOutcome outcome) {
    _showMessage(switch (outcome.result) {
      DeleteResult.done => Strings.videosDeleted(
        outcome.deleted.length,
        totalVideoBytes(outcome.deleted),
      ),
      DeleteResult.partial => Strings.videosDeletedPartly(
        outcome.deleted.length,
        outcome.failedCount,
      ),
      DeleteResult.cancelled => Strings.videosDeleteCancelled,
      DeleteResult.unsupported => Strings.deleteUnsupported,
      DeleteResult.failed => Strings.videosDeleteFailed,
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final ready = _controller.phase == VideosPhase.ready;
        return DefaultTabController(
          length: 4,
          child: Scaffold(
            appBar: AppBar(
              title: const Text(Strings.videosTitle),
              actions: [
                if (widget.pcServices case final services?)
                  IconButton(
                    tooltip: Strings.pcSettingsTitle,
                    onPressed: () => _openPcSettings(services),
                    icon: const Icon(Icons.computer),
                  ),
              ],
              bottom: ready
                  ? const TabBar(
                      isScrollable: true,
                      tabs: [
                        Tab(text: Strings.videosBySize),
                        Tab(text: Strings.videosDuplicate),
                        Tab(text: Strings.videosShort),
                        Tab(text: Strings.videosKept),
                      ],
                    )
                  : null,
            ),
            body: switch (_controller.phase) {
              VideosPhase.loading => const Center(
                child: CircularProgressIndicator(),
              ),
              VideosPhase.denied => _buildMessage(
                Strings.videosDenied,
                showSettings: true,
              ),
              VideosPhase.failed => _buildMessage(Strings.videosFailed),
              VideosPhase.ready => _buildTabs(),
            },
            bottomNavigationBar: ready && _controller.videos.isNotEmpty
                ? _buildBar()
                : null,
          ),
        );
      },
    );
  }

  Widget _buildMessage(String message, {bool showSettings = false}) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _controller.load,
              child: const Text(Strings.retry),
            ),
            if (showSettings)
              TextButton(
                onPressed: widget.library.openSettings,
                child: const Text(Strings.openSettings),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabs() {
    return Column(
      children: [
        if (_controller.limitedAccess)
          _buildNotice(
            Strings.videosLimited,
            Strings.chooseMore,
            _controller.busy ? null : _chooseMore,
          ),
        if (_controller.checking) ...[
          LinearProgressIndicator(
            value: _controller.checkedCount / _controller.checkTotal,
          ),
          _buildNotice(
            Strings.checkingDuplicates(
              _controller.checkedCount,
              _controller.checkTotal,
            ),
            Strings.stop,
            _controller.stopChecking,
          ),
        ] else if (_controller.uncheckedCount > 0)
          _buildNotice(
            Strings.uncheckedVideos(_controller.uncheckedCount),
            Strings.retry,
            _controller.busy ? null : _controller.checkDuplicates,
          ),
        Expanded(
          child: TabBarView(
            children: [
              _buildList(
                '${Strings.videosHint}\n${Strings.videosTrashNote}',
                Strings.videosEmpty,
                _controller.videos,
              ),
              _buildDuplicates(),
              _buildList(
                Strings.videosShortHint(shortVideoLimit.inSeconds),
                Strings.videosNoShort,
                _controller.shortVideos,
              ),
              _buildList(
                Strings.videosKeptHint,
                Strings.videosNoKept,
                _controller.keptVideos,
                kept: true,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildNotice(String text, String action, VoidCallback? onPressed) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Expanded(child: Text(text)),
          TextButton(onPressed: onPressed, child: Text(action)),
        ],
      ),
    );
  }

  Widget _buildHint(String text) => Padding(
    padding: const EdgeInsets.all(16),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: Theme.of(context).textTheme.bodySmall,
    ),
  );

  Widget _buildList(
    String hint,
    String empty,
    List<VideoInfo> videos, {
    bool kept = false,
  }) {
    if (videos.isEmpty) return Center(child: _buildHint(empty));
    return ListView.builder(
      itemCount: videos.length + 1,
      itemBuilder: (context, index) => index == 0
          ? _buildHint(
              _controller.keptLoadFailed
                  ? '$hint\n${Strings.keptVideosLoadFailed}'
                  : hint,
            )
          : _buildTile(videos[index - 1], kept: kept),
    );
  }

  Widget _buildDuplicates() {
    final groups = _controller.duplicates;
    if (groups.isEmpty) {
      // Đang so dở thì chưa kết luận được là không có clip trùng.
      return Center(
        child: _controller.checking
            ? const CircularProgressIndicator()
            : _buildHint(Strings.videosNoDuplicates),
      );
    }
    final emptiedIds = {
      for (final copies in _controller.fullySelected)
        for (final video in copies) video.id,
    };
    return ListView.builder(
      itemCount: groups.length,
      itemBuilder: (context, index) {
        final group = groups[index];
        final first = group.videos.first;
        return Card(
          key: ValueKey(first.id),
          margin: const EdgeInsets.all(8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Text(
                  Strings.duplicateTitle(
                    group.videos.length + group.protectedCount,
                    first.fileSize,
                  ),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              if (group.protectedCount > 0)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(Strings.protectedCopies(group.protectedCount)),
                ),
              if (emptiedIds.contains(first.id))
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    Strings.allCopiesSelected,
                    style: TextStyle(
                      color: AppColors.delete,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              for (final video in group.videos) _buildTile(video),
            ],
          ),
        );
      },
    );
  }

  Widget _buildTile(VideoInfo video, {bool kept = false}) {
    return VideoTile(
      key: ValueKey(video.id),
      library: widget.library,
      video: video,
      isKept: _controller.isKept(video),
      isUnchecked: !_controller.checking && _controller.isUnchecked(video),
      onOpen: () => _openPreview(video),
      action: kept
          ? TextButton(
              onPressed: _controller.busy ? null : () => _forgetKept(video),
              child: const Text(Strings.forgetKeptVideo),
            )
          : Checkbox(
              value: _controller.isSelected(video),
              semanticLabel: Strings.selectVideo,
              onChanged: (_) => _controller.toggle(video),
            ),
    );
  }

  Widget _buildBar() {
    final selected = _controller.selectedVideos;
    final enabled = selected.isNotEmpty && !_controller.busy;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              selected.isEmpty
                  ? Strings.noVideoSelected
                  : Strings.videosSelected(
                      selected.length,
                      totalVideoBytes(selected),
                    ),
            ),
            const SizedBox(height: 8),
            if (widget.pcServices case final services?) ...[
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: enabled ? () => _sendToPc(services) : null,
                  icon: const Icon(Icons.drive_file_move_outline),
                  label: const Text(Strings.sendToPc),
                ),
              ),
              const SizedBox(height: 8),
            ],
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
