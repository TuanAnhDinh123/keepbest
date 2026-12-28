import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:keepbest/data/temp_copies.dart';

void main() {
  late Directory folder;
  setUp(() => folder = Directory.systemTemp.createTempSync('keepbest_copies'));
  tearDown(() => folder.deleteSync(recursive: true));

  test('dùng chung một bản sao, chỉ xóa khi mọi nơi đã dùng xong', () async {
    var created = 0;
    final ready = Completer<void>();
    final copies = TempCopies((id) async {
      created++;
      await ready.future;
      return File('${folder.path}/$id')..writeAsStringSync('clip');
    });
    final both = Future.wait([copies.acquire('a'), copies.acquire('a')]);
    ready.complete();
    final file = (await both).first!;
    expect(created, 1);

    copies.release('a');
    expect(file.existsSync(), isTrue);
    copies.release('a');
    expect(file.existsSync(), isFalse);

    await copies.acquire('a');
    expect(created, 2);
    copies.release('a');
  });

  test('chép lỗi hoặc không có file thì lần sau thử lại được', () async {
    var attempt = 0;
    final copies = TempCopies((id) async {
      attempt++;
      if (attempt == 1) throw StateError('hết bộ nhớ');
      if (attempt == 2) return null;
      return File('${folder.path}/$id')..writeAsStringSync('clip');
    });
    await expectLater(copies.acquire('a'), throwsStateError);
    expect(await copies.acquire('a'), isNull);
    expect(await copies.acquire('a'), isNotNull);
    copies.release('a');
  });
}
