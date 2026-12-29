import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:keepbest/data/analysis_cache.dart';
import 'package:keepbest/data/pc_share_store.dart';
import 'package:keepbest/data/pc_transfer.dart';
import 'package:keepbest/data/photo_library.dart';
import 'package:keepbest/data/resolved_store.dart';
import 'package:keepbest/data/transfer_device.dart';
import 'package:keepbest/data/video_library.dart';
import 'package:keepbest/features/duplicates/duplicates_page.dart';
import 'package:keepbest/features/transfer/pc_services.dart';
import 'package:keepbest/features/videos/videos_page.dart';
import 'package:keepbest/ui/app_theme.dart';
import 'package:keepbest/ui/strings.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  // Giấy phép của font Be Vietnam Pro phải đi kèm app.
  LicenseRegistry.addLicense(() async* {
    final license = await rootBundle.loadString('assets/fonts/OFL.txt');
    yield LicenseEntryWithLineBreaks(['Be Vietnam Pro'], license);
    // Thư viện chép file vào thư mục share, đi kèm dart_smb2.
    for (final (name, file) in [
      ('libsmb2', 'libsmb2-LGPL-2.1.txt'),
      ('OpenSSL', 'openssl-Apache-2.0.txt'),
    ]) {
      yield LicenseEntryWithLineBreaks([
        name,
      ], await rootBundle.loadString('assets/licenses/$file'));
    }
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
      pcServices: defaultTargetPlatform == TargetPlatform.android
          ? (
              transfer: SmbPcTransfer(),
              store: SecurePcShareStore(),
              device: AndroidTransferDevice(),
            )
          : null,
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
    this.pcServices,
  });

  final PhotoLibrary library;
  final AnalysisCache cache;
  final ResolvedStore resolvedStore;
  final VideoLibrary videoLibrary;
  final VideoCache videoCache;
  final KeptVideoStore keptVideoStore;

  /// `null` nếu máy này chưa hỗ trợ chép clip sang PC.
  final PcServices? pcServices;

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
          pcServices: pcServices,
        ),
      ),
    );
  }
}
