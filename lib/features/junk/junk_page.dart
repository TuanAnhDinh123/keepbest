import 'package:keepbest/core/junk/junk_photos.dart';
import 'package:keepbest/core/photo_info.dart';
import 'package:keepbest/data/photo_library.dart';
import 'package:keepbest/features/duplicates/duplicates_controller.dart';
import 'package:keepbest/features/junk/junk_category_page.dart';
import 'package:keepbest/ui/strings.dart';
import 'package:material_ui/material_ui.dart';

/// Các mục ảnh linh tinh, mỗi mục có số ảnh và tổng dung lượng.
class JunkPage extends StatelessWidget {
  const JunkPage({super.key, required this.controller, required this.library});

  final DuplicatesController controller;
  final PhotoLibrary library;

  static String title(JunkCategory category) => switch (category) {
    JunkCategory.screenshot => Strings.screenshots,
    JunkCategory.dark => Strings.darkPhotos,
    JunkCategory.blurry => Strings.blurryPhotos,
  };

  static IconData _icon(JunkCategory category) => switch (category) {
    JunkCategory.screenshot => Icons.screenshot_outlined,
    JunkCategory.dark => Icons.dark_mode_outlined,
    JunkCategory.blurry => Icons.blur_on,
  };

  void _open(BuildContext context, JunkCategory category) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => JunkCategoryPage(
          controller: controller,
          library: library,
          category: category,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(Strings.junkTitle)),
      body: ListenableBuilder(
        listenable: controller,
        builder: (context, _) => ListView(
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(Strings.junkIntro),
            ),
            for (final category in JunkCategory.values)
              _buildCategory(context, category),
          ],
        ),
      ),
    );
  }

  Widget _buildCategory(BuildContext context, JunkCategory category) {
    final photos = controller.junkIn(category);
    return ListTile(
      leading: Icon(_icon(category)),
      title: Text(title(category)),
      subtitle: Text(Strings.photosAndSize(photos.length, totalBytes(photos))),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => _open(context, category),
    );
  }
}
