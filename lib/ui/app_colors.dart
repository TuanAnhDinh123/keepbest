import 'package:material_ui/material_ui.dart';

/// Màu dùng chung, lấy từ icon app: nền xanh đêm, xanh ngọc và xanh chanh.
abstract final class AppColors {
  static const background = Color(0xFF0A1626);

  /// Nền của thẻ, nổi trên [background].
  static const card = Color(0xFF13233A);

  /// Nền của nút phụ nằm trên [card].
  static const cardHigh = Color(0xFF20344F);
  static const text = Color(0xFFF2F6FB);
  static const textMuted = Color(0xFFA9B8CC);

  /// Tấm được giữ lại, cũng là màu chính của app.
  static const keep = Color(0xFF5EEAD4);
  static const onKeep = Color(0xFF06251F);

  /// Tấm được chọn để xóa.
  static const delete = Color(0xFFFF9B8C);
  static const onDelete = Color(0xFF3A0A04);

  /// Ảnh linh tinh.
  static const junk = Color(0xFFA3E635);

  /// Ảnh mới giống các ảnh đã xử lý.
  static const newPhoto = Color(0xFF8EC5FF);
  static const favorite = Color(0xFFFF7EB0);
}
