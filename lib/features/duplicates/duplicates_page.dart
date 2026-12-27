import 'package:keepbest/core/grouping/duplicate_selection.dart';
import 'package:keepbest/core/junk/junk_photos.dart';
import 'package:keepbest/core/photo_info.dart';
import 'package:keepbest/data/analysis_cache.dart';
import 'package:keepbest/data/photo_library.dart';
import 'package:keepbest/data/resolved_store.dart';
import 'package:keepbest/features/duplicates/delete_message.dart';
import 'package:keepbest/features/duplicates/duplicates_controller.dart';
import 'package:keepbest/features/duplicates/photo_tile.dart';
import 'package:keepbest/features/duplicates/photo_viewer_page.dart';
import 'package:keepbest/features/duplicates/resolved_page.dart';
import 'package:keepbest/features/junk/junk_page.dart';
import 'package:keepbest/ui/app_colors.dart';
import 'package:keepbest/ui/strings.dart';
import 'package:material_ui/material_ui.dart';

class DuplicatesPage extends StatefulWidget {
  const DuplicatesPage({
    super.key,
    required this.library,
    required this.cache,
    required this.resolvedStore,
    required this.buildVideosPage,
  });

  final PhotoLibrary library;
  final AnalysisCache cache;
  final ResolvedStore resolvedStore;

  /// Màn hình “Clip”, tách riêng để phần ảnh không phụ thuộc vào phần clip.
  final WidgetBuilder buildVideosPage;

  @override
  State<DuplicatesPage> createState() => _DuplicatesPageState();
}

class _DuplicatesPageState extends State<DuplicatesPage> {
  static const _maxThreshold = 20;

  late final _controller = DuplicatesController(
    widget.library,
    widget.cache,
    widget.resolvedStore,
  );

  /// Giá trị tạm khi đang kéo thanh trượt, thả tay mới gom nhóm lại.
  double? _draggedThreshold;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _chooseMorePhotos() async {
    await widget.library.chooseMorePhotos();
    if (mounted) await _controller.scan();
  }

  void _openViewer(DuplicateGroup group, int index) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => PhotoViewerPage(
          controller: _controller,
          library: widget.library,
          photos: group.photos,
          initialIndex: index,
          buildActions: (photo) {
            final group = _controller.groupOf(photo.id);
            if (group == null) return null;
            return GroupPhotoActions(
              controller: _controller,
              group: group,
              photo: photo,
            );
          },
        ),
      ),
    );
  }

  void _openResolved() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) =>
            ResolvedPage(controller: _controller, library: widget.library),
      ),
    );
  }

  void _openJunk() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) =>
            JunkPage(controller: _controller, library: widget.library),
      ),
    );
  }

  void _openVideos() {
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: widget.buildVideosPage));
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _keepAll(DuplicateGroup group) async {
    final saved = await _controller.keepAll(group);
    if (mounted) _showMessage(saved ? Strings.keptAll : Strings.keepAllFailed);
  }

  /// Cảnh báo nếu trong [groups] có nhóm không còn tấm nào được giữ. Hộp thoại
  /// xác nhận của hệ thống vẫn hiện sau bước này.
  Future<bool> _confirmNothingKept(List<DuplicateGroup> groups) async {
    final emptied = groups.where(_controller.isAllSelected).toList();
    if (emptied.isEmpty) return true;
    final photos = [for (final group in emptied) ...group.photos];
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.warning_amber, color: AppColors.delete),
        title: const Text(Strings.deleteAllTitle),
        content: Text(
          Strings.deleteAllWarning(
            emptied.length,
            photos.length,
            photos.where((photo) => photo.isFavorite).length,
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

  /// Xóa các ảnh đang chọn trong [group], hoặc trong mọi nhóm nếu để `null`.
  Future<void> _delete([DuplicateGroup? group]) async {
    final confirmed = await _confirmNothingKept(
      group == null ? _controller.groups : [group],
    );
    if (!mounted) return;
    if (!confirmed) return _showMessage(Strings.deleteCancelled);
    final outcome = await (group == null
        ? _controller.deleteSelected()
        : _controller.deleteGroup(group));
    if (!mounted) return;
    final message = deleteMessage(outcome);
    _showMessage(
      outcome.resolvedSaved
          ? message
          : '$message\n${Strings.resolvedSaveFailed}',
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final done = _controller.phase == ScanPhase.done;
        return Scaffold(
          appBar: AppBar(
            title: const Text(Strings.appName),
            actions: [
              if (done)
                TextButton(
                  onPressed: _controller.working ? null : _controller.scan,
                  child: const Text(Strings.rescan),
                ),
              IconButton(
                onPressed: _openResolved,
                tooltip: Strings.resolvedTitle,
                icon: const Icon(Icons.task_alt),
              ),
            ],
          ),
          body: switch (_controller.phase) {
            ScanPhase.idle => _buildMessage(Strings.intro),
            ScanPhase.denied => _buildMessage(
              Strings.accessDenied,
              showSettings: true,
            ),
            ScanPhase.failed => _buildMessage(Strings.scanFailed),
            ScanPhase.scanning => _buildProgress(),
            ScanPhase.done => _buildResults(),
          },
          bottomNavigationBar: done && _controller.groups.isNotEmpty
              ? _buildDeleteBar()
              : null,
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
            FilledButton.icon(
              onPressed: _controller.scan,
              icon: const Icon(Icons.search),
              label: const Text(Strings.scan),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _openVideos,
              icon: const Icon(Icons.movie_outlined),
              label: const Text(Strings.openVideos),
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

  Widget _buildProgress() {
    final total = _controller.totalCount;
    final scanned = _controller.scannedCount;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            LinearProgressIndicator(value: total == 0 ? null : scanned / total),
            const SizedBox(height: 16),
            Text(
              total == 0 ? Strings.preparing : Strings.scanning(scanned, total),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _controller.stopRequested
                  ? null
                  : _controller.stopScan,
              icon: const Icon(Icons.stop),
              label: Text(
                _controller.stopRequested ? Strings.stopping : Strings.stop,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Phần đầu trang cuộn cùng danh sách, để màn hình nhỏ vẫn đủ chỗ xem ảnh.
  Widget _buildResults() {
    final groups = _controller.groups;
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(child: _buildHeader()),
        if (groups.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  _controller.resolvedGroups.isEmpty
                      ? Strings.noGroups
                      : Strings.noGroupsLeft,
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.all(12),
            sliver: SliverList.builder(
              itemCount: groups.length,
              itemBuilder: (context, index) =>
                  _buildGroup(index + 1, groups[index]),
              // Khi một nhóm bị bỏ khỏi danh sách, các nhóm còn lại giữ
              // nguyên trạng thái (không tải lại thumbnail).
              findChildIndexCallback: (key) {
                final index = groups.indexWhere(
                  (group) => _groupKey(group) == key,
                );
                return index < 0 ? null : index;
              },
            ),
          ),
      ],
    );
  }

  Widget _buildHeader() {
    final groups = _controller.groups;
    return Column(
      children: [
        if (_controller.limitedAccess) _buildLimitedAccessNotice(),
        _buildJunkEntry(),
        ListTile(
          leading: const Icon(Icons.movie_outlined),
          title: const Text(Strings.videosTitle),
          subtitle: const Text(Strings.videosEntryHint),
          trailing: const Icon(Icons.chevron_right),
          onTap: _openVideos,
        ),
        _buildThresholdSlider(),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            [
              if (_controller.scannedCount < _controller.totalCount)
                Strings.stopped(
                  _controller.scannedCount,
                  _controller.totalCount,
                ),
              Strings.summary(groups.length, _controller.scannedCount),
              if (_controller.unreadableCount > 0)
                Strings.unreadable(_controller.unreadableCount),
              if (_controller.resolvedLoadFailed) Strings.resolvedLoadFailed,
              if (groups.isNotEmpty) Strings.hint,
            ].join('\n'),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      ],
    );
  }

  Widget _buildLimitedAccessNotice() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          const Expanded(child: Text(Strings.limitedAccess)),
          TextButton(
            onPressed: _controller.working ? null : _chooseMorePhotos,
            child: const Text(Strings.chooseMore),
          ),
        ],
      ),
    );
  }

  Widget _buildJunkEntry() {
    final photos = [
      for (final category in JunkCategory.values)
        ..._controller.junkIn(category),
    ];
    return ListTile(
      leading: const Icon(Icons.cleaning_services_outlined),
      title: const Text(Strings.junkTitle),
      subtitle: Text(Strings.photosAndSize(photos.length, totalBytes(photos))),
      trailing: const Icon(Icons.chevron_right),
      onTap: _openJunk,
    );
  }

  Widget _buildThresholdSlider() {
    final value = _draggedThreshold ?? _controller.threshold.toDouble();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Column(
        children: [
          Text(Strings.threshold(value.round())),
          Row(
            children: [
              const Text(Strings.strict),
              Expanded(
                child: Slider(
                  value: value,
                  max: _maxThreshold.toDouble(),
                  divisions: _maxThreshold,
                  label: '${value.round()}',
                  onChanged: _controller.working
                      ? null
                      : (value) => setState(() => _draggedThreshold = value),
                  onChangeEnd: (value) {
                    setState(() => _draggedThreshold = null);
                    _controller.setThreshold(value.round());
                  },
                ),
              ),
              const Text(Strings.loose),
            ],
          ),
        ],
      ),
    );
  }

  static Key _groupKey(DuplicateGroup group) => ValueKey(group.photos.first.id);

  Widget _buildGroup(int number, DuplicateGroup group) {
    final selected = _controller.selectedIn(group);
    return Padding(
      key: _groupKey(group),
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  Strings.groupTitle(number, group.photos.length),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              TextButton.icon(
                onPressed: selected.isEmpty || _controller.busy
                    ? null
                    : () => _delete(group),
                style: TextButton.styleFrom(foregroundColor: AppColors.delete),
                icon: const Icon(Icons.delete_outline),
                label: Text(Strings.deleteGroupButton(selected.length)),
              ),
            ],
          ),
          Wrap(
            spacing: 8,
            children: [
              OutlinedButton(
                onPressed: _controller.busy ? null : () => _keepAll(group),
                child: const Text(Strings.keepAll),
              ),
              OutlinedButton(
                onPressed: _controller.busy
                    ? null
                    : () => _controller.selectAll(group),
                child: const Text(Strings.selectAll),
              ),
            ],
          ),
          if (group.photos.any(_controller.wasKept))
            const Text(Strings.hasNewPhotos),
          if (_controller.isAllSelected(group))
            const Text(
              Strings.nothingKept,
              style: TextStyle(
                color: AppColors.delete,
                fontWeight: FontWeight.bold,
              ),
            ),
          const SizedBox(height: 4),
          GridView.count(
            crossAxisCount: 3,
            mainAxisSpacing: 4,
            crossAxisSpacing: 4,
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              for (final (index, photo) in group.photos.indexed)
                PhotoTile(
                  key: ValueKey(photo.id),
                  library: widget.library,
                  photo: photo,
                  isSelected: _controller.isSelected(group, photo),
                  isSuggested: photo.id == group.suggested.id,
                  isNew: _controller.isNew(group, photo),
                  wasKept: _controller.wasKept(photo),
                  onOpen: () => _openViewer(group, index),
                  onToggle: () => _controller.toggle(group, photo),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDeleteBar() {
    final selected = _controller.selectedPhotos;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: FilledButton.icon(
          onPressed: selected.isEmpty || _controller.busy ? null : _delete,
          icon: const Icon(Icons.delete_outline),
          label: Text(
            selected.isEmpty
                ? Strings.nothingSelected
                : Strings.deleteButton(selected.length, totalBytes(selected)),
          ),
        ),
      ),
    );
  }
}
