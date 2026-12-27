import 'package:keepbest/data/photo_library.dart';
import 'package:keepbest/features/duplicates/duplicates_controller.dart';
import 'package:keepbest/features/junk/selectable_photo_grid.dart';
import 'package:keepbest/ui/strings.dart';
import 'package:material_ui/material_ui.dart';

/// Các ảnh lẻ đã chọn giữ, có thể bỏ quyết định để ảnh được gợi ý lại.
class KeptSinglesPage extends StatefulWidget {
  const KeptSinglesPage({
    super.key,
    required this.controller,
    required this.library,
  });

  final DuplicatesController controller;
  final PhotoLibrary library;

  @override
  State<KeptSinglesPage> createState() => _KeptSinglesPageState();
}

class _KeptSinglesPageState extends State<KeptSinglesPage> {
  final Set<String> _selected = {};

  Future<void> _forget() async {
    final done = await widget.controller.forgetKeptSingles({..._selected});
    if (!mounted) return;
    if (done) setState(_selected.clear);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(done ? Strings.forgotKept : Strings.keepSelectedFailed),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final controller = widget.controller;
        final ids = controller.keptSingles.toList();
        final busy = controller.busy || controller.phase == ScanPhase.scanning;
        return Scaffold(
          appBar: AppBar(title: const Text(Strings.keptSinglesTitle)),
          body: ids.isEmpty
              ? const Center(child: Text(Strings.keptSinglesEmpty))
              : Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Text(
                        Strings.keptSinglesHint,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                    Expanded(
                      child: SelectablePhotoGrid(
                        library: widget.library,
                        photoIds: ids,
                        isSelected: (index) => _selected.contains(ids[index]),
                        onToggle: (index) => setState(() {
                          final id = ids[index];
                          if (!_selected.remove(id)) _selected.add(id);
                        }),
                      ),
                    ),
                  ],
                ),
          bottomNavigationBar: ids.isEmpty
              ? null
              : SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: FilledButton.icon(
                      onPressed: _selected.isEmpty || busy ? null : _forget,
                      icon: const Icon(Icons.undo),
                      label: Text(Strings.forgetKept(_selected.length)),
                    ),
                  ),
                ),
        );
      },
    );
  }
}
