import 'package:keepbest/data/analysis_cache.dart';
import 'package:keepbest/data/photo_library.dart';
import 'package:keepbest/features/duplicates/duplicates_page.dart';
import 'package:keepbest/ui/strings.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  runApp(
    KeepbestApp(library: DevicePhotoLibrary(), cache: SqliteAnalysisCache()),
  );
}

class KeepbestApp extends StatelessWidget {
  const KeepbestApp({super.key, required this.library, required this.cache});

  final PhotoLibrary library;
  final AnalysisCache cache;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: Strings.appName,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.green),
      ),
      home: DuplicatesPage(library: library, cache: cache),
    );
  }
}
