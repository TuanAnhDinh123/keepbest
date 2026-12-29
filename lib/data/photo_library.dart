import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:keepbest/core/hashing/dhash.dart';
import 'package:keepbest/core/junk/junk_photos.dart';
import 'package:keepbest/core/photo_info.dart';
import 'package:photo_manager/photo_manager.dart';

enum PhotoAccess { denied, limited, full }

/// Nơi lấy thumbnail để hiển thị, dùng chung cho ảnh và clip.
abstract interface class ThumbnailSource {
  /// Thumbnail dạng JPEG. [large] là bản nét hơn, cho ảnh hiện to trong nhóm.
  Future<Uint8List?> loadThumbnail(String id, {bool large = false});
}

/// Xin quyền xem ảnh và clip trong cùng một lần hỏi, rồi trả về quyền của riêng
/// [type]. Nhờ vậy không có quyền xem clip thì phần ảnh vẫn dùng được.
Future<PhotoAccess> requestMediaAccess(RequestType type) async {
  PermissionRequestOption option(RequestType type) => PermissionRequestOption(
    androidPermission: AndroidPermission(type: type, mediaLocation: false),
  );
  await PhotoManager.requestPermissionExtend(
    requestOption: option(RequestType.common),
  );
  final state = await PhotoManager.getPermissionState(
    requestOption: option(type),
  );
  return switch (state) {
    PermissionState.authorized => PhotoAccess.full,
    PermissionState.limited => PhotoAccess.limited,
    _ => PhotoAccess.denied,
  };
}

/// Cổng truy cập thư viện ảnh của điện thoại.
abstract interface class PhotoLibrary implements ThumbnailSource {
  Future<PhotoAccess> requestAccess();

  /// Mở bảng chọn thêm ảnh và clip khi người dùng chỉ cho phép một phần ảnh.
  Future<void> chooseMorePhotos();

  Future<void> openSettings();

  /// Số ảnh app được phép xem.
  Future<int> countPhotos();

  /// Lấy một trang ảnh theo thứ tự mới nhất trước, chưa có dấu vân tay và dung
  /// lượng. Trang có thể ít hơn [count] nếu có ảnh đã mất file.
  Future<List<PhotoInfo>> loadPhotos({required int start, required int count});

  Future<int> fileSize(String id);

  /// Pixel của thumbnail nhỏ, dùng để phân tích ảnh. Đổi kích thước thumbnail
  /// thì phải tăng `analysisVersion`.
  Future<RgbaImage?> loadSmallPixels(String id);

  /// Ảnh độ phân giải cao để xem toàn màn hình và phóng to.
  Future<Uint8List?> loadFullImage(String id);

  /// Ảnh đã xóa có khôi phục được không: Android 11 trở lên có thùng rác, iOS
  /// có album “Đã xóa gần đây”.
  Future<bool> supportsTrash();

  /// Chuyển ảnh vào thùng rác sau một lần xác nhận của hệ thống.
  /// Trả về id các ảnh đã chuyển, rỗng nếu người dùng từ chối.
  Future<Set<String>> moveToTrash(List<String> ids);
}

class DevicePhotoLibrary implements PhotoLibrary {
  static const _analysisThumbnailSize = ThumbnailSize.square(256);
  static const _displayThumbnailSize = ThumbnailSize.square(300);
  static const _largeThumbnailSize = ThumbnailSize.square(720);
  static const _android11 = 30;

  /// Cờ ảnh chụp màn hình của iOS (PHAssetMediaSubtype.photoScreenshot).
  /// Android luôn báo 0, nên ở đó dựa vào thư mục.
  static const _iosScreenshotFlag = 1 << 2;

  /// Cạnh dài tối đa của ảnh khi xem toàn màn hình. Đủ nét để phóng to xem
  /// chi tiết mà không giải mã nguyên ảnh 48–200 MP làm tốn bộ nhớ.
  static const _fullImageMaxSide = 4096;

  /// Mới nhất trước theo ngày tạo (Android: DATE_ADDED).
  static final _newestFirst = FilterOptionGroup(orders: const [OrderOption()]);

  /// Lấy thumbnail, dung lượng hay xóa ảnh chỉ cần id, nên không phải giữ thông
  /// tin của cả thư viện trong bộ nhớ.
  static AssetEntity _imageWithId(String id) =>
      AssetEntity(id: id, typeInt: AssetType.image.index, width: 0, height: 0);

  @override
  Future<PhotoAccess> requestAccess() => requestMediaAccess(RequestType.image);

  @override
  Future<void> chooseMorePhotos() =>
      PhotoManager.presentLimited(type: RequestType.common);

  @override
  Future<void> openSettings() => PhotoManager.openSetting();

  @override
  Future<int> countPhotos() => PhotoManager.getAssetCount(
    type: RequestType.image,
    filterOption: _newestFirst,
  );

  @override
  Future<List<PhotoInfo>> loadPhotos({
    required int start,
    required int count,
  }) async {
    final page = await PhotoManager.getAssetListRange(
      start: start,
      end: start + count,
      type: RequestType.image,
      filterOption: _newestFirst,
    );
    return [
      for (final asset in page)
        PhotoInfo(
          id: asset.id,
          takenAt: asset.createDateTime,
          // Ảnh chụp dọc trên Android thường lưu nằm ngang kèm góc xoay, nên
          // phải lấy kích thước đã xoay đúng chiều.
          width: asset.orientatedWidth,
          height: asset.orientatedHeight,
          modifiedAt: asset.modifiedDateSecond ?? 0,
          isFavorite: asset.isFavorite,
          isScreenshot:
              asset.subtype & _iosScreenshotFlag != 0 ||
              isScreenshotFolder(asset.relativePath),
        ),
    ];
  }

  @override
  Future<int> fileSize(String id) => _imageWithId(id).fileSize;

  @override
  Future<RgbaImage?> loadSmallPixels(String id) async {
    final encoded = await _imageWithId(id)
        .thumbnailDataWithSize(_analysisThumbnailSize, quality: 95);
    if (encoded == null) return null;

    final codec = await ui.instantiateImageCodec(encoded);
    try {
      final image = (await codec.getNextFrame()).image;
      try {
        final pixels = await image.toByteData();
        if (pixels == null) return null;
        return RgbaImage(
          pixels.buffer.asUint8List(pixels.offsetInBytes, pixels.lengthInBytes),
          image.width,
          image.height,
        );
      } finally {
        image.dispose();
      }
    } finally {
      codec.dispose();
    }
  }

  @override
  Future<Uint8List?> loadThumbnail(String id, {bool large = false}) =>
      _imageWithId(id).thumbnailDataWithSize(
        large ? _largeThumbnailSize : _displayThumbnailSize,
        quality: 85,
      );

  @override
  Future<Uint8List?> loadFullImage(String id) async {
    final asset = await AssetEntity.fromId(id);
    if (asset == null) return null;
    // Kích thước đã xoay đúng chiều, để ảnh trả về không bị cắt hay méo.
    final size = asset.orientatedSize;
    final longest = math.max(size.width, size.height);
    if (longest <= 0) {
      return asset.thumbnailDataWithSize(
        const ThumbnailSize.square(2048),
        quality: 90,
      );
    }
    // Không phóng to ảnh vốn đã nhỏ hơn giới hạn.
    final scale = math.min(1.0, _fullImageMaxSide / longest);
    return asset.thumbnailDataWithSize(
      ThumbnailSize(
        math.max(1, (size.width * scale).round()),
        math.max(1, (size.height * scale).round()),
      ),
      quality: 90,
    );
  }

  @override
  Future<bool> supportsTrash() async {
    if (Platform.isIOS) return true;
    if (!Platform.isAndroid) return false;
    final sdk = int.tryParse(await PhotoManager.systemVersion()) ?? 0;
    return sdk >= _android11;
  }

  @override
  Future<Set<String>> moveToTrash(List<String> ids) async {
    if (ids.isEmpty) return {};
    if (Platform.isIOS) {
      // iOS hỏi xác nhận rồi chuyển vào album “Đã xóa gần đây”. Kết quả rỗng
      // nếu người dùng từ chối.
      return (await PhotoManager.editor.deleteWithIds(ids)).toSet();
    }
    final moved = await PhotoManager.editor.android.moveToTrash([
      for (final id in ids) _imageWithId(id),
    ]);
    return moved.toSet();
  }
}
