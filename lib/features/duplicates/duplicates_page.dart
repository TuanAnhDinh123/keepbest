import 'package:keepbest/core/grouping/duplicate_selection.dart';
import 'package:keepbest/core/junk/junk_photos.dart';
import 'package:keepbest/core/photo_info.dart';
import 'package:keepbest/data/analysis_cache.dart';
import 'package:keepbest/data/photo_library.dart';
import 'package:keepbest/data/resolved_store.dart';
import 'package:keepbest/features/duplicates/delete_message.dart';
import 'package:keepbest/features/duplicates/duplicate_group_card.dart';
import 'package:keepbest/features/duplicates/duplicates_controller.dart';
import 'package:keepbest/features/duplicates/photo_tile.dart';
import 'package:keepbest/features/duplicates/photo_viewer_page.dart';
import 'package:keepbest/features/duplicates/resolved_page.dart';
import 'package:keepbest/features/duplicates/threshold_sheet.dart';
import 'package:keepbest/features/junk/junk_page.dart';
import 'package:keepbest/ui/app_colors.dart';
import 'package:keepbest/ui/ring_gauge.dart';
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
  late final _controller = DuplicatesController(
    widget.library,
    widget.cache,
    widget.resolvedStore,
  );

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
          markOf: (photo) {
            final group = _controller.groupOf(photo.id);
            if (group == null) return null;
            return _controller.isSelected(group, photo)
                ? const PhotoBadge.delete(size: 18)
                : const PhotoBadge.keep(size: 18);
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

  void _openThreshold() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => ThresholdSheet(controller: _controller),
    );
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
        return Scaffold(
          appBar: AppBar(
            title: const Text(Strings.appName),
            actions: [
              if (_controller.phase == ScanPhase.done)
                IconButton(
                  onPressed: _controller.working ? null : _controller.scan,
                  tooltip: Strings.rescan,
                  icon: const Icon(Icons.refresh),
                ),
              IconButton(
                onPressed: _openResolved,
                tooltip: Strings.resolvedTitle,
                icon: const Icon(Icons.task_alt),
              ),
              const SizedBox(width: 8),
            ],
          ),
          body: switch (_controller.phase) {
            ScanPhase.idle => _buildMessage(Icons.auto_awesome, Strings.intro),
            ScanPhase.denied => _buildMessage(
              Icons.lock_outline,
              Strings.accessDenied,
              showSettings: true,
            ),
            ScanPhase.failed => _buildMessage(
              Icons.error_outline,
              Strings.scanFailed,
            ),
            ScanPhase.scanning => _buildProgress(),
            ScanPhase.done => _buildResults(),
          },
        );
      },
    );
  }

  /// Bố cục chung khi chưa có kết quả: vòng ở giữa, chữ và nút bên dưới.
  Widget _buildCentered(List<Widget> children) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: children),
      ),
    );
  }

  Widget _buildMessage(
    IconData icon,
    String message, {
    bool showSettings = false,
  }) {
    return _buildCentered([
      RingGauge(
        segments: const [
          (value: 7, color: AppColors.keep),
          (value: 0, color: AppColors.junk),
        ],
        total: 10,
        child: Icon(icon, size: 64, color: AppColors.text),
      ),
      const SizedBox(height: 28),
      Text(
        message,
        textAlign: TextAlign.center,
        style: const TextStyle(color: AppColors.textMuted, height: 1.5),
      ),
      const SizedBox(height: 28),
      FilledButton.icon(
        onPressed: _controller.scan,
        style: FilledButton.styleFrom(minimumSize: const Size(200, 54)),
        icon: const Icon(Icons.search),
        label: const Text(Strings.scan),
      ),
      const SizedBox(height: 8),
      TextButton.icon(
        onPressed: _openVideos,
        icon: const Icon(Icons.movie_outlined),
        label: const Text(Strings.openVideos),
      ),
      if (showSettings)
        TextButton(
          onPressed: widget.library.openSettings,
          child: const Text(Strings.openSettings),
        ),
    ]);
  }

  Widget _buildProgress() {
    final total = _controller.totalCount;
    final scanned = _controller.scannedCount;
    return _buildCentered([
      RingGauge(
        segments: [(value: scanned, color: AppColors.keep)],
        total: total,
        child: Text(
          total == 0 ? '…' : '${scanned * 100 ~/ total}%',
          style: _bigNumber,
        ),
      ),
      const SizedBox(height: 24),
      Text(
        total == 0 ? Strings.preparing : Strings.scanning(scanned, total),
        style: const TextStyle(color: AppColors.textMuted),
      ),
      const SizedBox(height: 24),
      OutlinedButton.icon(
        onPressed: _controller.stopRequested ? null : _controller.stopScan,
        icon: const Icon(Icons.stop),
        label: Text(
          _controller.stopRequested ? Strings.stopping : Strings.stop,
        ),
      ),
    ]);
  }

  static const _bigNumber = TextStyle(
    fontSize: 44,
    height: 1.1,
    fontWeight: FontWeight.w700,
  );

  /// Phần đầu trang cuộn cùng danh sách, để màn hình nhỏ vẫn đủ chỗ xem ảnh.
  Widget _buildResults() {
    final groups = _controller.groups;
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverToBoxAdapter(child: _buildHeader()),
        ),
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
                  style: const TextStyle(color: AppColors.textMuted),
                ),
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverList.builder(
              itemCount: groups.length,
              itemBuilder: (context, index) => _buildGroup(groups[index]),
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
        // Xóa mọi nhóm một lượt chỉ hợp lý khi đã xem hết, nên để ở cuối.
        if (groups.length > 1) SliverToBoxAdapter(child: _buildDeleteAll()),
        SliverPadding(
          padding: EdgeInsets.only(
            bottom: 16 + MediaQuery.paddingOf(context).bottom,
          ),
        ),
      ],
    );
  }

  Widget _buildHeader() {
    final groups = _controller.groups;
    final notes = [
      if (_controller.scannedCount < _controller.totalCount)
        Strings.stopped(_controller.scannedCount, _controller.totalCount),
      if (_controller.unreadableCount > 0)
        Strings.unreadable(_controller.unreadableCount),
      if (_controller.resolvedLoadFailed) Strings.resolvedLoadFailed,
    ];
    final junk = [
      for (final category in JunkCategory.values)
        ..._controller.junkIn(category),
    ];
    return Column(
      children: [
        if (_controller.limitedAccess) _buildLimitedAccessNotice(),
        const SizedBox(height: 8),
        _buildRing(totalBytes(_controller.selectedPhotos), totalBytes(junk)),
        const SizedBox(height: 20),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _EntryCard(
                  icon: Icons.cleaning_services_outlined,
                  color: AppColors.junk,
                  title: Strings.junkTitle,
                  subtitle: Strings.photosAndSize(
                    junk.length,
                    totalBytes(junk),
                  ),
                  onTap: _openJunk,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _EntryCard(
                  icon: Icons.movie_outlined,
                  color: AppColors.newPhoto,
                  title: Strings.videosTitle,
                  subtitle: Strings.videosEntryHint,
                  onTap: _openVideos,
                ),
              ),
            ],
          ),
        ),
        if (notes.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              notes.join('\n'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: AppColors.textMuted),
            ),
          ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Text.rich(
                TextSpan(
                  text: Strings.duplicatesTitle,
                  children: [
                    TextSpan(
                      text: '  ${Strings.number(groups.length)}',
                      style: const TextStyle(color: AppColors.keep),
                    ),
                  ],
                ),
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            IconButton(
              onPressed: _openThreshold,
              tooltip: Strings.thresholdTitle,
              icon: const Icon(Icons.tune),
            ),
          ],
        ),
        const SizedBox(height: 4),
      ],
    );
  }

  Widget _buildRing(int duplicateBytes, int junkBytes) {
    final (value, unit) = Strings.sizeParts(duplicateBytes + junkBytes);
    return RingGauge(
      segments: [
        (value: duplicateBytes, color: AppColors.keep),
        (value: junkBytes, color: AppColors.junk),
      ],
      total: duplicateBytes + junkBytes,
      child: Column(
        children: [
          const Text(
            Strings.canFree,
            style: TextStyle(fontSize: 13, color: AppColors.textMuted),
          ),
          Text(value, style: _bigNumber),
          Text(unit, style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _buildLimitedAccessNotice() {
    return Row(
      children: [
        const Expanded(child: Text(Strings.limitedAccess)),
        TextButton(
          onPressed: _controller.working ? null : _chooseMorePhotos,
          child: const Text(Strings.chooseMore),
        ),
      ],
    );
  }

  static Key _groupKey(DuplicateGroup group) => ValueKey(group.photos.first.id);

  Widget _buildGroup(DuplicateGroup group) {
    return DuplicateGroupCard(
      key: _groupKey(group),
      controller: _controller,
      library: widget.library,
      group: group,
      onOpen: (index) => _openViewer(group, index),
      onKeepAll: () => _keepAll(group),
      onDelete: () => _delete(group),
    );
  }

  Widget _buildDeleteAll() {
    final selected = _controller.selectedPhotos;
    return Center(
      child: TextButton.icon(
        onPressed: selected.isEmpty || _controller.busy ? null : _delete,
        style: TextButton.styleFrom(foregroundColor: AppColors.delete),
        icon: const Icon(Icons.delete_outline),
        label: Text(
          selected.isEmpty
              ? Strings.nothingSelected
              : Strings.deleteButton(selected.length, totalBytes(selected)),
        ),
      ),
    );
  }
}

/// Lối vào một mục dọn dẹp khác, nằm dưới vòng dung lượng.
class _EntryCard extends StatelessWidget {
  const _EntryCard({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: color),
              const SizedBox(height: 10),
              Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
