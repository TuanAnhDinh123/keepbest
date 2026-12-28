import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:keepbest/data/analysis_cache.dart';
import 'package:keepbest/data/photo_library.dart';
import 'package:keepbest/data/resolved_store.dart';
import 'package:keepbest/data/video_library.dart';
import 'package:keepbest/features/duplicates/duplicates_page.dart';
import 'package:keepbest/features/videos/videos_page.dart';
import 'package:keepbest/ui/app_theme.dart';
import 'package:keepbest/ui/strings.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  // Giấy phép của font Be Vietnam Pro phải đi kèm app.
  LicenseRegistry.addLicense(() async* {
    final license = await rootBundle.loadString('assets/fonts/OFL.txt');
    yield LicenseEntryWithLineBreaks(['Be Vietnam Pro'], license);
  });
  final photos = DevicePhotoLibrary();
  final cache = SqliteAnalysisCache();
  final decisions = SqliteResolvedStore();
  runApp(
    KeepbestApp(
      library: photos,
      cache: cache,
      resolvedStore: decisions,
      videoLibrary: DeviceVideoLibrary(photos),
      videoCache: cache,
      keptVideoStore: decisions,
    ),
  );
}

class KeepbestApp extends StatelessWidget {
  const KeepbestApp({
    super.key,
    required this.library,
    required this.cache,
    required this.resolvedStore,
    required this.videoLibrary,
    required this.videoCache,
    required this.keptVideoStore,
  });

  final PhotoLibrary library;
  final AnalysisCache cache;
  final ResolvedStore resolvedStore;
  final VideoLibrary videoLibrary;
  final VideoCache videoCache;
  final KeptVideoStore keptVideoStore;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: Strings.appName,
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: DuplicatesPage(
        library: library,
        cache: cache,
        resolvedStore: resolvedStore,
        buildVideosPage: (context) => VideosPage(
          library: videoLibrary,
          cache: videoCache,
          keptStore: keptVideoStore,
        ),
      ),
    );
  }
}
