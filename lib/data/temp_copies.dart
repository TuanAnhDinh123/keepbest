import 'dart:io';

/// Quản lý bản sao tạm của clip. iOS không cho đọc thẳng file trong thư viện mà
/// phải chép ra bộ nhớ riêng của app. Clip có thể nặng vài GB, nên bản sao được
/// dùng chung và xóa ngay khi không còn ai dùng. Clip gốc không bị đụng tới.
class TempCopies {
  TempCopies(this._create);

  final Future<File?> Function(String id) _create;
  final Map<String, _Copy> _copies = {};

  /// Lấy bản sao của clip. Khác `null` thì phải gọi [release] khi dùng xong.
  Future<File?> acquire(String id) async {
    final copy = _copies.putIfAbsent(id, () => _Copy(_create(id)));
    copy.users++;
    try {
      final file = copy.file = await copy.creating;
      if (file == null) release(id);
      return file;
    } catch (_) {
      release(id);
      rethrow;
    }
  }

  // Xóa đồng bộ để không ai kịp xin lại đúng file đang bị xóa.
  void release(String id) {
    final copy = _copies[id];
    if (copy == null || --copy.users > 0) return;
    _copies.remove(id);
    try {
      copy.file?.deleteSync();
    } on FileSystemException {
      // Còn sót thì lần mở app sau sẽ dọn.
    }
  }
}

class _Copy {
  _Copy(this.creating);

  final Future<File?> creating;
  File? file;
  int users = 0;
}
