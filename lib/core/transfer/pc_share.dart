/// Thư mục share trên PC và tài khoản để đăng nhập.
class PcShare {
  const PcShare({
    required this.host,
    required this.share,
    required this.user,
    required this.password,
    this.folder = '',
  });

  /// Tên máy hoặc địa chỉ IP, có thể kèm cổng: `DESKTOP-ABC`,
  /// `192.168.1.10:445`.
  final String host;
  final String share;
  final String user;
  final String password;

  /// Thư mục con trong [share], ví dụ `android` hoặc `dien thoai/android`. Rỗng
  /// thì chép thẳng vào [share].
  final String folder;

  /// Đường dẫn của file [name], tính từ [share].
  String pathOf(String name) => folder.isEmpty ? name : '$folder/$name';

  Map<String, String> toJson() => {
    'host': host,
    'share': share,
    'user': user,
    'password': password,
    'folder': folder,
  };

  /// `null` nếu dữ liệu thiếu hoặc sai kiểu.
  static PcShare? fromJson(Object? json) => switch (json) {
    {
          'host': final String host,
          'share': final String share,
          'user': final String user,
          'password': final String password,
        } &&
        final Map<Object?, Object?> json =>
      PcShare(
        host: host,
        share: share,
        user: user,
        password: password,
        folder: switch (json['folder']) {
          final String folder => folder,
          _ => '',
        },
      ),
    _ => null,
  };
}

/// Tách địa chỉ người dùng gõ hoặc dán vào. Nhận cả `192.168.1.10`,
/// `\\192.168.1.10\Clip\android` và `smb://192.168.1.10/Clip`.
({String host, String? share, String folder}) parseShareAddress(String input) {
  final parts = splitPath(
    input.trim().replaceFirst(RegExp('^smb:', caseSensitive: false), ''),
  );
  return (
    host: parts.isEmpty ? '' : parts.first,
    share: parts.length > 1 ? parts[1] : null,
    folder: parts.skip(2).join('/'),
  );
}

/// Các phần của một đường dẫn, gõ `/` hay `\` đều được.
List<String> splitPath(String path) => path
    .split(RegExp(r'[\\/]+'))
    .map((part) => part.trim())
    .where((part) => part.isNotEmpty && part != '.' && part != '..')
    .toList();

const _maxNameLength = 200;

/// Đổi tên file cho hợp với Windows: bỏ ký tự cấm, tên thiết bị (`CON`, `NUL`…),
/// dấu chấm và khoảng trắng ở cuối.
String windowsFileName(String name) {
  var (base, extension) = _splitExtension(
    name
        .replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1f]'), '_')
        .replaceFirst(RegExp(r'[. ]+$'), ''),
  );
  if (base.trim().isEmpty) base = 'clip';
  if (RegExp(
    r'^(con|prn|aux|nul|com\d|lpt\d)(\..*)?$',
    caseSensitive: false,
  ).hasMatch(base)) {
    base = '_$base';
  }
  if (base.length > _maxNameLength) base = base.substring(0, _maxNameLength);
  return '$base$extension';
}

/// Tên thứ [copy] khi tên gốc đã có file khác dùng: `a.mp4` → `a (2).mp4`.
String numberedFileName(String name, int copy) {
  if (copy <= 1) return name;
  final (base, extension) = _splitExtension(name);
  return '$base ($copy)$extension';
}

(String, String) _splitExtension(String name) {
  final dot = name.lastIndexOf('.');
  return dot <= 0 || name.length - dot > 10
      ? (name, '')
      : (name.substring(0, dot), name.substring(dot));
}
