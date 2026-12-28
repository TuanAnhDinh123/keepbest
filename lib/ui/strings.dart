import 'package:flutter/foundation.dart';

/// Toàn bộ chữ trên giao diện, gom một chỗ để sau này dễ thêm tiếng Anh.
abstract final class Strings {
  static const appName = 'Keepbest';

  static bool get _isIOS => defaultTargetPlatform == TargetPlatform.iOS;

  /// Nơi chứa ảnh và clip đã xóa, còn khôi phục được.
  static String get _trash => _isIOS ? 'album “Đã xóa gần đây”' : 'thùng rác';

  /// Mục cấp quyền xem ảnh và clip trong Cài đặt.
  static String get _accessSetting => _isIOS ? 'mục Ảnh' : 'mục Quyền';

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

  static String get accessDenied =>
      'Keepbest cần quyền xem ảnh để tìm ảnh trùng. '
      'Hãy mở Cài đặt, vào $_accessSetting và cho phép truy cập ảnh.';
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
      'Chạm vào ảnh để đổi giữa giữ và xóa. Chạm kính lúp ở góc để xem lớn.';
  static const noGroupsLeft =
      'Không còn nhóm nào cần duyệt ở ngưỡng này. '
      'Các nhóm đã xong nằm trong mục “Đã xử lý”.';
  static String groupTitle(int number, int photos) =>
      'Nhóm $number · $photos ảnh';
  static const keep = 'Giữ';
  static const delete = 'Xóa';
  static const suggested = 'Đề xuất';
  static const newPhoto = 'Mới';
  static const keptBefore = 'Đã chọn giữ';
  static const viewLarge = 'Xem lớn';
  static const keepAll = 'Giữ tất cả';
  static const selectAll = 'Chọn xóa hết';
  static const nothingKept = 'Không giữ lại tấm nào trong nhóm này';
  static const hasNewPhotos = 'Có ảnh mới giống các ảnh bạn đã chọn giữ';
  static String deleteGroupButton(int count) => 'Xóa $count ảnh';

  static String viewerPosition(int index, int total) => '$index/$total';
  static const favorite = 'Yêu thích';
  static const keeping = 'Đang giữ';
  static const keepThis = 'Giữ ảnh này';
  static const markDelete = 'Chọn xóa';
  static const markedDelete = 'Sẽ xóa';

  static const deleteAllTitle = 'Không giữ lại tấm nào?';
  static String deleteAllWarning(int groups, int photos, int favorites) => [
    groups == 1
        ? 'Cả $photos ảnh trong nhóm sẽ bị xóa, không còn tấm nào được giữ.'
        : '${number(groups)} nhóm (${number(photos)} ảnh) sẽ bị xóa hết, '
              'không còn tấm nào được giữ trong các nhóm đó.',
    if (favorites > 0) 'Trong đó có ${number(favorites)} ảnh yêu thích.',
  ].join('\n\n');
  static const cancel = 'Hủy';
  static const deleteAllConfirm = 'Vẫn xóa hết';

  static const keptAll = 'Đã giữ tất cả và chuyển nhóm vào mục “Đã xử lý”.';
  static const resolvedSaveFailed =
      'Không lưu được vào mục “Đã xử lý”, nhóm có thể hiện lại ở lần quét sau.';
  static const keepAllFailed = 'Không lưu được, nhóm vẫn ở danh sách duyệt.';
  static const resolvedTitle = 'Đã xử lý';
  static const resolvedEmpty =
      'Chưa có nhóm nào. Nhóm sẽ vào đây sau khi bạn xóa xong các ảnh đã chọn '
      'hoặc bấm “Giữ tất cả”.';
  static const resolvedLoadFailed =
      'Không đọc được danh sách “Đã xử lý”, nhóm cũ có thể hiện lại.';
  static String resolvedSummary(int kept, int deleted) => kept == 0
      ? 'Đã xóa hết ${number(deleted)} ảnh'
      : [
          'Giữ ${number(kept)} ảnh',
          if (deleted > 0) 'đã xóa ${number(deleted)} ảnh',
        ].join(' · ');
  static const restore = 'Đưa lại vào danh sách duyệt';
  static const restored =
      'Đã đưa ra khỏi mục “Đã xử lý”. Nhóm sẽ hiện trong danh sách duyệt khi '
      'quét thấy từ 2 ảnh giống nhau.';
  static const restoreFailed = 'Chưa đưa lại được. Bạn thử lại nhé.';
  static String date(DateTime value) =>
      '${value.day.toString().padLeft(2, '0')}/'
      '${value.month.toString().padLeft(2, '0')}/${value.year}';

  static const junkTitle = 'Dọn ảnh linh tinh';
  static const junkIntro =
      'App chỉ gợi ý, không chọn sẵn ảnh nào. Không gồm ảnh yêu thích, ảnh bạn '
      'đã giữ và ảnh trong nhóm trùng chưa duyệt.';
  static const screenshots = 'Ảnh chụp màn hình';
  static const darkPhotos = 'Ảnh quá tối';
  static const blurryPhotos = 'Ảnh mờ';
  static String photoCount(int count) => '${number(count)} ảnh';
  static String photosAndSize(int count, int bytes) =>
      '${photoCount(count)} · ${megabytes(bytes)} MB';
  static const junkEmpty = 'Không có ảnh nào trong mục này.';
  static const junkHint = 'Chạm vào ảnh để chọn. Chạm kính lúp để xem lớn.';
  static const selectAllPhotos = 'Chọn tất cả';
  static const deselectAll = 'Bỏ chọn';
  static const select = 'Chọn ảnh này';
  static const selected = 'Đã chọn';
  static const noneSelected = 'Chưa chọn ảnh nào';
  static String selectedSummary(int count, int bytes) =>
      'Đã chọn ${photosAndSize(count, bytes)}';
  static const keepSelected = 'Giữ lại';
  static String keptSelected(int count) =>
      'Đã giữ lại ${photoCount(count)}, lần quét sau không hiện nữa. '
      'Muốn đổi ý thì vào mục “Đã xử lý”.';
  static const keepSelectedFailed = 'Không lưu được. Bạn thử lại nhé.';
  static const keptSinglesTitle = 'Ảnh lẻ đã giữ';
  static const keptSinglesEmpty = 'Không còn ảnh lẻ nào đã giữ.';
  static const keptSinglesHint =
      'Chọn ảnh rồi bấm “Bỏ quyết định giữ” để ảnh được gợi ý lại. '
      'Không có ảnh nào bị xóa.';
  static String forgetKept(int count) =>
      count == 0 ? 'Bỏ quyết định giữ' : 'Bỏ quyết định giữ (${number(count)})';
  static const forgotKept = 'Đã bỏ quyết định giữ, ảnh có thể được gợi ý lại.';

  static const imageLoadFailed = 'Không tải được ảnh';

  static String deleteButton(int count, int bytes) =>
      'Xóa $count ảnh (${megabytes(bytes)} MB)';
  static const nothingSelected = 'Chưa chọn ảnh nào để xóa';
  static String deleted(int count, int bytes) =>
      'Đã chuyển $count ảnh (${megabytes(bytes)} MB) vào $_trash. '
      'Dung lượng được giải phóng khi $_trash được dọn.';
  static String deletedPartly(int deleted, int failed) =>
      'Đã chuyển $deleted ảnh vào $_trash, $failed ảnh không xóa được.';
  static const deleteCancelled = 'Đã hủy, không có ảnh nào bị xóa.';
  static const deleteUnsupported =
      'Bản thử nghiệm chỉ xóa được trên Android 11 trở lên, '
      'vì máy cũ hơn không có thùng rác để khôi phục.';
  static String get deleteFailed => 'Không chuyển được ảnh vào $_trash.';

  static const videosTitle = 'Clip';
  static const videosEntryHint = 'Clip nặng nhất, clip trùng và clip quá ngắn';
  static const openVideos = 'Xem clip theo dung lượng';
  static const videosBySize = 'Nặng nhất';
  static const videosDuplicate = 'Trùng y hệt';
  static const videosShort = 'Quá ngắn';
  static const videosKept = 'Đã giữ';
  static String get videosDenied =>
      'Bạn chưa cho phép xem clip nên phần này chưa dùng được, phần ảnh vẫn '
      'chạy bình thường. Muốn dùng thì mở Cài đặt, vào $_accessSetting và cho phép '
      'truy cập ảnh và video.';
  static const videosLimited = 'Bạn chỉ cho phép xem một phần clip.';
  static const videosFailed = 'Có lỗi khi đọc danh sách clip.';
  static const retry = 'Thử lại';
  static const videosHint =
      'Chạm vào clip để xem trước, chạm ô vuông để chọn. App không chọn sẵn '
      'clip nào.';
  static String get videosTrashNote =>
      'Clip đã xóa có thể còn trong $_trash của máy và vẫn chiếm chỗ cho tới '
      'khi bạn dọn $_trash.';
  static const videosEmpty = 'Không có clip nào.';
  static const videosNoDuplicates = 'Không tìm thấy clip trùng y hệt nào.';
  static const videosNoShort = 'Không có clip nào quá ngắn.';
  static const videosNoKept = 'Bạn chưa chọn giữ clip nào.';
  static String videosShortHint(int seconds) =>
      'Clip ngắn hơn $seconds giây. Không gồm clip yêu thích và clip bạn đã giữ.';
  static const videosKeptHint =
      'Các clip này không được gợi ý xóa nữa. Bỏ quyết định giữ thì clip có thể '
      'được gợi ý lại, không có clip nào bị xóa.';
  static String checkingDuplicates(int done, int total) =>
      'Đang so clip trùng: ${number(done)}/${number(total)} clip';
  static String uncheckedVideos(int count) =>
      '${videoCount(count)} chưa kiểm tra trùng được.';
  static const keptVideosLoadFailed =
      'Không đọc được danh sách clip đã giữ, clip cũ có thể hiện lại.';
  static const videoInCloud = 'Chỉ có trên đám mây – chưa kiểm tra được';
  static const videoUnchecked = 'Chưa kiểm tra trùng được';
  static const videoCloudNoPreview =
      'Clip này chỉ có trên đám mây. App không tự tải về nên chưa xem được.';
  static const videoPlayFailed = 'Không phát được clip này.';
  static const play = 'Phát';
  static const pause = 'Tạm dừng';
  static const selectVideo = 'Chọn clip này';
  static String duplicateTitle(int copies, int bytesEach) =>
      '${number(copies)} bản giống hệt · mỗi bản ${fileSize(bytesEach)}';
  static String protectedCopies(int count) =>
      'Còn ${number(count)} bản khác không gợi ý xóa vì là yêu thích hoặc bạn '
      'đã giữ.';
  static const allCopiesSelected = 'Bạn đang chọn xóa hết mọi bản';
  static const deleteCopiesTitle = 'Xóa hết mọi bản?';
  static String deleteCopiesWarning(int groups, int favorites) => [
    groups == 1
        ? 'Bạn đang chọn mọi bản của một clip trùng. Xóa xong sẽ không còn bản '
              'nào.'
        : 'Có ${number(groups)} clip trùng mà bạn đang chọn mọi bản. Xóa xong '
              'sẽ không còn bản nào của các clip đó.',
    if (favorites > 0) 'Trong đó có ${number(favorites)} clip yêu thích.',
  ].join('\n\n');
  static String videoCount(int count) => '${number(count)} clip';
  static const noVideoSelected = 'Chưa chọn clip nào';
  static String videosSelected(int count, int bytes) =>
      'Đã chọn ${videoCount(count)} · ${fileSize(bytes)}';
  static String videosKeptDone(int count) =>
      'Đã giữ ${videoCount(count)}, lần sau không gợi ý nữa.';
  static const forgetKeptVideo = 'Bỏ giữ';
  static String videosDeleted(int count, int bytes) =>
      'Đã chuyển ${videoCount(count)} (${fileSize(bytes)}) vào $_trash. '
      'Clip vẫn chiếm chỗ cho tới khi $_trash được dọn.';
  static String videosDeletedPartly(int deleted, int failed) =>
      'Đã chuyển ${videoCount(deleted)} vào $_trash, '
      '${videoCount(failed)} không xóa được.';
  static const videosDeleteCancelled = 'Đã hủy, không có clip nào bị xóa.';
  static String get videosDeleteFailed => 'Không chuyển được clip vào $_trash.';

  /// Thời lượng clip: 75 giây → "1:15", 1 giờ → "1:00:00".
  static String videoDuration(Duration? value) {
    if (value == null) return 'Không rõ thời lượng';
    if (value < const Duration(seconds: 1)) return 'Dưới 1 giây';
    String two(int number) => number.toString().padLeft(2, '0');
    final minutes = value.inMinutes % 60;
    final seconds = two(value.inSeconds % 60);
    return value.inHours > 0
        ? '${value.inHours}:${two(minutes)}:$seconds'
        : '$minutes:$seconds';
  }

  /// Dung lượng một file, tự đổi sang GB khi lớn.
  static String fileSize(int bytes) {
    if (bytes <= 0) return 'Không rõ dung lượng';
    const gigabyte = 1024 * 1024 * 1024;
    return bytes < gigabyte
        ? '${megabytes(bytes)} MB'
        : '${(bytes / gigabyte).toStringAsFixed(2).replaceAll('.', ',')} GB';
  }

  /// Số có dấu chấm ngăn cách hàng nghìn: 1200 → "1.200".
  static String number(int value) => value.toString().replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => '.',
  );

  static String megabytes(int bytes) =>
      (bytes / (1024 * 1024)).toStringAsFixed(1).replaceAll('.', ',');
}
