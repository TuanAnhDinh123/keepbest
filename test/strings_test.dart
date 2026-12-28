import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keepbest/ui/strings.dart';

void main() {
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  test('chỉ đúng nơi khôi phục ảnh trên từng hệ điều hành', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    expect(Strings.deleted(1, 0), contains('Đã xóa gần đây'));
    expect(Strings.videosTrashNote, contains('Đã xóa gần đây'));
    expect(Strings.accessDenied, isNot(contains('mục Quyền')));

    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    expect(Strings.deleted(1, 0), contains('thùng rác'));
    expect(Strings.accessDenied, contains('mục Quyền'));
  });
}
