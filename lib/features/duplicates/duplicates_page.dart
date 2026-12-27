import 'package:keepbest/core/grouping/duplicate_selection.dart';
import 'package:keepbest/core/photo_info.dart';
import 'package:keepbest/data/analysis_cache.dart';
import 'package:keepbest/data/photo_library.dart';
import 'package:keepbest/features/duplicates/duplicates_controller.dart';
import 'package:keepbest/features/duplicates/photo_tile.dart';
import 'package:keepbest/features/duplicates/photo_viewer_page.dart';
import 'package:keepbest/ui/app_colors.dart';
import 'package:keepbest/ui/strings.dart';
import 'package:material_ui/material_ui.dart';

class DuplicatesPage extends StatefulWidget {
  const DuplicatesPage({super.key, required this.library, required this.cache});

  final PhotoLibrary library;
  final AnalysisCache cache;

  @override
  State<DuplicatesPage> createState() => _DuplicatesPageState();
}

class _DuplicatesPageState extends State<DuplicatesPage> {
  static const _maxThreshold = 20;

  late final _controller = DuplicatesController(widget.library, widget.cache);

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
        ),
      ),
    );
  }

  Future<void> _delete(Future<DeleteOutcome> deletion) async {
    final outcome = await deletion;
    if (!mounted) return;
    final message = switch (outcome.result) {
      DeleteResult.done => Strings.deleted(
        outcome.deleted.length,
        outcome.deletedBytes,
      ),
      DeleteResult.partial => Strings.deletedPartly(
        outcome.deleted.length,
        outcome.failedCount,
      ),
      DeleteResult.cancelled => Strings.deleteCancelled,
      DeleteResult.unsupported => Strings.deleteUnsupported,
      DeleteResult.failed => Strings.deleteFailed,
    };
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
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
                  onPressed: _controller.deleting ? null : _controller.scan,
                  child: const Text(Strings.rescan),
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

  Widget _buildResults() {
    final groups = _controller.groups;
    return Column(
      children: [
        if (_controller.limitedAccess) _buildLimitedAccessNotice(),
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
              if (groups.isNotEmpty) Strings.hint,
            ].join('\n'),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        Expanded(
          child: groups.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(32),
                    child: Text(Strings.noGroups, textAlign: TextAlign.center),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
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

  Widget _buildLimitedAccessNotice() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          const Expanded(child: Text(Strings.limitedAccess)),
          TextButton(
            onPressed: _controller.deleting ? null : _chooseMorePhotos,
            child: const Text(Strings.chooseMore),
          ),
        ],
      ),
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
                  onChanged: _controller.deleting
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
                    : () => _delete(_controller.deleteGroup(group)),
                style: TextButton.styleFrom(foregroundColor: AppColors.delete),
                icon: const Icon(Icons.delete_outline),
                label: Text(Strings.deleteGroupButton(selected.length)),
              ),
            ],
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
                  isKeeper: photo.id == group.keeper.id,
                  isSelected: _controller.isSelected(group, photo),
                  onOpen: () => _openViewer(group, index),
                  onToggle: () => _controller.toggle(group, photo),
                  onKeep: () => _controller.setKeeper(group, photo),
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
          onPressed: selected.isEmpty || _controller.busy
              ? null
              : () => _delete(_controller.deleteSelected()),
          icon: const Icon(Icons.delete_outline),
          label: Text(
            selected.isEmpty
                ? Strings.nothingSelected
                : Strings.deleteButton(selected.length, _totalBytes(selected)),
          ),
        ),
      ),
    );
  }

  static int _totalBytes(List<PhotoInfo> photos) =>
      photos.fold(0, (total, photo) => total + photo.fileSize);
}
