import 'package:keepbest/core/grouping/resolved_group.dart';
import 'package:keepbest/data/photo_library.dart';
import 'package:keepbest/features/duplicates/duplicates_controller.dart';
import 'package:keepbest/features/duplicates/photo_thumbnail.dart';
import 'package:keepbest/features/junk/kept_singles_page.dart';
import 'package:keepbest/ui/strings.dart';
import 'package:material_ui/material_ui.dart';

/// Danh sách các nhóm đã xử lý và lối vào các ảnh lẻ đã giữ, có thể đưa lại vào
/// danh sách duyệt.
class ResolvedPage extends StatefulWidget {
  const ResolvedPage({
    super.key,
    required this.controller,
    required this.library,
  });

  final DuplicatesController controller;
  final PhotoLibrary library;

  @override
  State<ResolvedPage> createState() => _ResolvedPageState();
}

class _ResolvedPageState extends State<ResolvedPage> {
  static const _thumbnailSize = 88.0;

  late final Future<void> _loading = widget.controller.loadResolved();

  Future<void> _restore(ResolvedGroup group) async {
    final restored = await widget.controller.restore(group);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(restored ? Strings.restored : Strings.restoreFailed),
        ),
      );
  }

  void _openKeptSingles() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => KeptSinglesPage(
          controller: widget.controller,
          library: widget.library,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(Strings.resolvedTitle)),
      body: FutureBuilder<void>(
        future: _loading,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          return ListenableBuilder(
            listenable: widget.controller,
            builder: (context, _) => Column(
              children: [
                if (widget.controller.keptSingles.isNotEmpty)
                  ListTile(
                    leading: const Icon(Icons.photo_outlined),
                    title: const Text(Strings.keptSinglesTitle),
                    subtitle: Text(
                      Strings.photoCount(widget.controller.keptSingles.length),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: _openKeptSingles,
                  ),
                Expanded(child: _buildList()),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildList() {
    final groups = widget.controller.resolvedGroups;
    if (groups.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            widget.controller.resolvedLoadFailed
                ? Strings.resolvedLoadFailed
                : Strings.resolvedEmpty,
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: groups.length,
      itemBuilder: (context, index) => _buildGroup(groups[index]),
    );
  }

  Widget _buildGroup(ResolvedGroup group) {
    final keptIds = group.keptIds.toList();
    final busy =
        widget.controller.busy || widget.controller.phase == ScanPhase.scanning;
    return Card(
      key: ValueKey(group.id),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              Strings.resolvedSummary(keptIds.length, group.deletedCount),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Text(
              Strings.date(group.resolvedAt),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (keptIds.isNotEmpty) ...[
              const SizedBox(height: 8),
              SizedBox(
                height: _thumbnailSize,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: keptIds.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 4),
                  itemBuilder: (context, index) => SizedBox(
                    width: _thumbnailSize,
                    child: PhotoThumbnail(
                      key: ValueKey(keptIds[index]),
                      library: widget.library,
                      photoId: keptIds[index],
                    ),
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: busy ? null : () => _restore(group),
                icon: const Icon(Icons.undo),
                label: const Text(Strings.restore),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
