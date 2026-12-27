/// Toàn bộ chữ trên giao diện, gom một chỗ để sau này dễ thêm tiếng Anh.
abstract final class Strings {
  static const appName = 'Keepbest';

  static const scan = 'Quét';
  static const rescan = 'Quét lại';
  static const intro =
      'Tìm ảnh trùng và gần giống trong thư viện ảnh của bạn.\n'
      'Ảnh chỉ được xử lý trên máy, không gửi đi đâu.';

  static const preparing = 'Đang chuẩn bị…';
  static String scanning(int done, int total) =>
      'Đã xử lý ${number(done)}/${number(total)} ảnh';
  static const stop = 'Dừng';
  static const stopping = 'Đang dừng…';
  static String stopped(int done, int total) =>
      'Đã dừng ở ${number(done)}/${number(total)} ảnh. '
      'Bấm “Quét lại” để quét tiếp phần còn lại.';

  static const accessDenied =
      'Keepbest cần quyền xem ảnh để tìm ảnh trùng. '
      'Hãy mở Cài đặt, vào mục Quyền và cho phép truy cập ảnh.';
  static const openSettings = 'Mở Cài đặt';
  static const limitedAccess = 'Bạn chỉ cho phép xem một phần ảnh.';
  static const chooseMore = 'Chọn thêm';
  static const scanFailed = 'Có lỗi khi quét ảnh. Bạn thử quét lại nhé.';

  static String threshold(int value) => 'Ngưỡng giống nhau: $value';
  static const strict = 'Chặt';
  static const loose = 'Lỏng';

  static String summary(int groups, int photos) =>
      'Tìm thấy ${number(groups)} nhóm trong ${number(photos)} ảnh';
  static String unreadable(int count) =>
      '${number(count)} ảnh không đọc được, đã bỏ qua';
  static const noGroups =
      'Không có ảnh nào giống nhau ở ngưỡng này. Thử kéo thanh trượt sang “Lỏng”.';
  static const hint =
      'Chạm vào ảnh để xem lớn. Chạm ô tròn ở góc để chọn xóa. '
      'Bấm “Giữ” để đổi tấm giữ lại.';
  static String groupTitle(int number, int photos) =>
      'Nhóm $number · $photos ảnh';
  static const keep = 'Giữ';
  static String deleteGroupButton(int count) => 'Xóa $count ảnh';

  static String viewerPosition(int index, int total) => '$index/$total';
  static const favorite = 'Yêu thích';
  static const keeping = 'Đang giữ';
  static const keepThis = 'Giữ ảnh này';
  static const markDelete = 'Chọn xóa';
  static const markedDelete = 'Sẽ xóa';
  static const imageLoadFailed = 'Không tải được ảnh';

  static String deleteButton(int count, int bytes) =>
      'Xóa $count ảnh (${megabytes(bytes)} MB)';
  static const nothingSelected = 'Chưa chọn ảnh nào để xóa';
  static String deleted(int count, int bytes) =>
      'Đã chuyển $count ảnh (${megabytes(bytes)} MB) vào thùng rác. '
      'Dung lượng được giải phóng khi thùng rác được dọn.';
  static String deletedPartly(int deleted, int failed) =>
      'Đã chuyển $deleted ảnh vào thùng rác, $failed ảnh không xóa được.';
  static const deleteCancelled = 'Đã hủy, không có ảnh nào bị xóa.';
  static const deleteUnsupported =
      'Bản thử nghiệm chỉ xóa được trên Android 11 trở lên, '
      'vì máy cũ hơn không có thùng rác để khôi phục.';
  static const deleteFailed = 'Không chuyển được ảnh vào thùng rác.';

  /// Số có dấu chấm ngăn cách hàng nghìn: 1200 → "1.200".
  static String number(int value) => value.toString().replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => '.',
  );

  static String megabytes(int bytes) =>
      (bytes / (1024 * 1024)).toStringAsFixed(1).replaceAll('.', ',');
}
