import 'package:flutter_test/flutter_test.dart';
import 'package:keepbest/core/transfer/pc_share.dart';

void main() {
  test('nhận địa chỉ PC ở nhiều cách viết', () {
    expect(parseShareAddress(' 192.168.1.10 '), (
      host: '192.168.1.10',
      share: null,
      folder: '',
    ));
    for (final input in [
      r'\\192.168.1.10\Clip',
      'smb://192.168.1.10/Clip/',
      '192.168.1.10/Clip',
    ]) {
      expect(parseShareAddress(input), (
        host: '192.168.1.10',
        share: 'Clip',
        folder: '',
      ), reason: input);
    }
    expect(parseShareAddress(' '), (host: '', share: null, folder: ''));
    expect(parseShareAddress(r'\\192.168.1.10\Clip\điện thoại\android\'), (
      host: '192.168.1.10',
      share: 'Clip',
      folder: 'điện thoại/android',
    ));
    expect(splitPath(r'..\android/'), ['android']);
  });

  test('tên file hợp với Windows', () {
    expect(windowsFileName('VID_2026.mp4'), 'VID_2026.mp4');
    expect(windowsFileName('Đà Lạt 1.mp4'), 'Đà Lạt 1.mp4');
    expect(windowsFileName('a:b?.mp4'), 'a_b_.mp4');
    expect(windowsFileName('clip. .'), 'clip');
    expect(windowsFileName('con.mp4'), '_con.mp4');
    expect(windowsFileName('${'a' * 300}.mp4'), '${'a' * 200}.mp4');
  });

  test('đánh số khi trùng tên', () {
    expect(numberedFileName('a.mp4', 1), 'a.mp4');
    expect(numberedFileName('a.b.mp4', 2), 'a.b (2).mp4');
    expect(numberedFileName('clip', 3), 'clip (3)');
  });

  test('lưu rồi đọc lại, dữ liệu hỏng thì bỏ qua', () {
    const share = PcShare(
      host: 'h',
      share: 's',
      user: 'u',
      password: 'p',
      folder: 'f',
    );
    expect(PcShare.fromJson({...share.toJson()}..remove('folder'))?.folder, '');
    expect(PcShare.fromJson(share.toJson())?.toJson(), share.toJson());
    expect(PcShare.fromJson({'host': 'h'}), isNull);
    expect(PcShare.fromJson('hỏng'), isNull);
  });
}
