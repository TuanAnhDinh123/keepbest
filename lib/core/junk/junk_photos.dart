import 'dart:math' as math;

import 'package:keepbest/core/photo_info.dart';

// ---------------------------------------------------------------------------
// CÁC NGƯỠNG CHỈNH ĐƯỢC. Chọn thiên về bỏ sót hơn là bắt nhầm. Sửa số ở đây
// không cần tăng `analysisVersion`, vì các chỉ số trong cache không đổi.
// ---------------------------------------------------------------------------

/// Ảnh bị coi là mờ khi ngay cả vùng nét nhất cũng thấp hơn số này.
/// Tăng lên thì bắt được nhiều ảnh mờ hơn nhưng dễ nhầm hơn.
const double blurryMaxRegionSharpness = 15;

/// Ảnh có độ tương phản thấp hơn số này (tường trơn, trời, sương mù) thì không
/// xét mờ, vì vốn không có chi tiết để đo. Giảm xuống thì bắt nhiều hơn.
const double blurryMinContrast = 25;

/// Ảnh gốc có cạnh ngắn nhỏ hơn số pixel này thì không xét mờ: ảnh nhỏ trông
/// mờ vì bị phóng to, không phải vì chụp hỏng.
const int blurryMinShortSide = 480;

/// Ảnh quá tối phải có độ sáng trung bình (0–255) không quá số này.
/// Tăng lên thì bắt nhiều hơn.
const double darkMaxBrightness = 20;

/// ... và vùng sáng nhất (0–255) cũng không quá số này. Nhờ vậy ảnh đêm có đèn,
/// có trăng không bị bắt. Tăng lên thì bắt nhiều hơn.
const double darkMaxHighlight = 50;

/// Tên thư mục chứa ảnh chụp màn hình, viết thường.
const Set<String> screenshotFolderNames = {'screenshots', 'screenshot'};

// ---------------------------------------------------------------------------

/// Các mục ảnh linh tinh, theo thứ tự ưu tiên: ảnh thuộc nhiều mục thì chỉ nằm
/// ở mục đứng trước.
enum JunkCategory { screenshot, dark, blurry }

/// Đường dẫn ảnh có nằm trong thư mục chụp màn hình không.
bool isScreenshotFolder(String? path) =>
    path != null &&
    path.toLowerCase().split('/').any(screenshotFolderNames.contains);

/// Mục của một ảnh, `null` nếu là ảnh bình thường hoặc không đọc được.
JunkCategory? classifyJunk(PhotoInfo photo) {
  final analysis = photo.analysis;
  if (analysis == null) return null;
  if (photo.isScreenshot) return JunkCategory.screenshot;

  if (analysis.brightness <= darkMaxBrightness &&
      analysis.highlight <= darkMaxHighlight) {
    return JunkCategory.dark;
  }

  final sharpness = analysis.regionSharpness;
  if (sharpness != null &&
      sharpness < blurryMaxRegionSharpness &&
      analysis.contrast >= blurryMinContrast &&
      math.min(photo.width, photo.height) >= blurryMinShortSide) {
    return JunkCategory.blurry;
  }
  return null;
}

/// Chia ảnh vào các mục, giữ nguyên thứ tự. Luôn có đủ các mục, kể cả mục rỗng.
///
/// Bỏ qua ảnh yêu thích và ảnh trong [excludedIds] (ảnh đã quyết định giữ, ảnh
/// đang nằm trong nhóm trùng chưa duyệt).
Map<JunkCategory, List<PhotoInfo>> findJunk(
  Iterable<PhotoInfo> photos, {
  Set<String> excludedIds = const {},
}) {
  final result = {
    for (final category in JunkCategory.values) category: <PhotoInfo>[],
  };
  for (final photo in photos) {
    if (photo.isFavorite || excludedIds.contains(photo.id)) continue;
    final category = classifyJunk(photo);
    if (category != null) result[category]!.add(photo);
  }
  return result;
}
