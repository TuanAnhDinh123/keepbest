import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:keepbest/core/hashing/dhash.dart';
import 'package:keepbest/core/photo_info.dart';
import 'package:photo_manager/photo_manager.dart';

enum PhotoAccess { denied, limited, full }

/// Cổng truy cập thư viện ảnh của điện thoại.
abstract interface class PhotoLibrary {
  Future<PhotoAccess> requestAccess();

  /// Mở bảng chọn thêm ảnh khi người dùng chỉ cho phép một phần ảnh.
  Future<void> chooseMorePhotos();

  Future<void> openSettings();

  /// Lấy ảnh theo thứ tự mới nhất trước, chưa có dấu vân tay và dung lượng.
  /// [limit] là `null` thì lấy toàn bộ thư viện.
  Future<List<PhotoInfo>> loadPhotos({int? limit});

  Future<int> fileSize(String id);

  /// Pixel của thumbnail nhỏ, dùng để tính dấu vân tay.
  Future<RgbaImage?> loadSmallPixels(String id);

  /// Thumbnail dạng JPEG để hiển thị.
  Future<Uint8List?> loadThumbnail(String id);

  /// Ảnh độ phân giải cao để xem toàn màn hình và phóng to.
  Future<Uint8List?> loadFullImage(String id);

  /// Máy có thùng rác hệ thống không (Android 11 trở lên).
  Future<bool> supportsTrash();

  /// Chuyển ảnh vào thùng rác sau một lần xác nhận của hệ thống.
  /// Trả về id các ảnh đã chuyển, rỗng nếu người dùng từ chối.
  Future<Set<String>> moveToTrash(List<String> ids);
}

class DevicePhotoLibrary implements PhotoLibrary {
  static const _hashThumbnailSize = ThumbnailSize.square(64);
  static const _displayThumbnailSize = ThumbnailSize.square(300);
  static const _android11 = 30;
  static const _pageSize = 500;

  /// Cạnh dài tối đa của ảnh khi xem toàn màn hình. Đủ nét để phóng to xem
  /// chi tiết mà không giải mã nguyên ảnh 48–200 MP làm tốn bộ nhớ.
  static const _fullImageMaxSide = 4096;

  final Map<String, AssetEntity> _assets = {};

  @override
  Future<PhotoAccess> requestAccess() async {
    final state = await PhotoManager.requestPermissionExtend(
      requestOption: const PermissionRequestOption(
        androidPermission: AndroidPermission(
          type: RequestType.image,
          mediaLocation: false,
        ),
      ),
    );
    return switch (state) {
      PermissionState.authorized => PhotoAccess.full,
      PermissionState.limited => PhotoAccess.limited,
      _ => PhotoAccess.denied,
    };
  }

  @override
  Future<void> chooseMorePhotos() =>
      PhotoManager.presentLimited(type: RequestType.image);

  @override
  Future<void> openSettings() => PhotoManager.openSetting();

  @override
  Future<List<PhotoInfo>> loadPhotos({int? limit}) async {
    // Mới nhất trước theo ngày tạo (Android: DATE_ADDED).
    final filter = FilterOptionGroup(orders: const [OrderOption()]);
    final total = await PhotoManager.getAssetCount(
      type: RequestType.image,
      filterOption: filter,
    );
    final count = limit == null ? total : math.min(limit, total);

    _assets.clear();
    final assets = <AssetEntity>[];
    for (var start = 0; start < count; start += _pageSize) {
      final page = await PhotoManager.getAssetListRange(
        start: start,
        end: math.min(start + _pageSize, count),
        type: RequestType.image,
        filterOption: filter,
      );
      // Thư viện có thể thay đổi giữa hai lần lấy trang, bỏ ảnh bị lặp.
      for (final asset in page) {
        if (_assets.containsKey(asset.id)) continue;
        _assets[asset.id] = asset;
        assets.add(asset);
      }
    }
    return [
      for (final asset in assets)
        PhotoInfo(
          id: asset.id,
          takenAt: asset.createDateTime,
          width: asset.width,
          height: asset.height,
          isFavorite: asset.isFavorite,
        ),
    ];
  }

  @override
  Future<int> fileSize(String id) async => await _assets[id]?.fileSize ?? 0;

  @override
  Future<RgbaImage?> loadSmallPixels(String id) async {
    final encoded = await _assets[id]?.thumbnailDataWithSize(
      _hashThumbnailSize,
      quality: 95,
    );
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
  Future<Uint8List?> loadThumbnail(String id) async =>
      _assets[id]?.thumbnailDataWithSize(_displayThumbnailSize, quality: 85);

  @override
  Future<Uint8List?> loadFullImage(String id) async {
    final asset = _assets[id];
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
    if (!Platform.isAndroid) return false;
    final sdk = int.tryParse(await PhotoManager.systemVersion()) ?? 0;
    return sdk >= _android11;
  }

  @override
  Future<Set<String>> moveToTrash(List<String> ids) async {
    final assets = [for (final id in ids) ?_assets[id]];
    if (assets.isEmpty) return {};
    final moved = await PhotoManager.editor.android.moveToTrash(assets);
    return moved.toSet();
  }
}
