import 'package:flutter_test/flutter_test.dart';
import 'package:keepbest/core/grouping/duplicate_selection.dart';
import 'package:keepbest/core/photo_info.dart';
import 'package:keepbest/core/scoring/choose_keeper.dart';

PhotoInfo photo(
  String id, {
  int width = 100,
  int fileSize = 1000,
  bool isFavorite = false,
}) {
  return PhotoInfo(
    id: id,
    takenAt: DateTime(2026),
    width: width,
    height: 100,
    fileSize: fileSize,
    isFavorite: isFavorite,
  );
}

void main() {
  List<String> selectedIds(DuplicateSelection selection) => [
    for (final p in selection.selectedPhotos) p.id,
  ];

  test('chọn tấm giữ theo yêu thích, độ phân giải rồi dung lượng', () {
    final small = photo('small', width: 50, fileSize: 9000);
    final large = photo('large', width: 200);
    final largeHeavy = photo('largeHeavy', width: 200, fileSize: 2000);
    final favorite = photo('favorite', width: 10, isFavorite: true);

    expect(chooseKeeper([small, large]).id, 'large');
    expect(chooseKeeper([small, large, largeHeavy]).id, 'largeHeavy');
    expect(chooseKeeper([small, largeHeavy, favorite]).id, 'favorite');
  });

  test('chọn sẵn mọi ảnh trừ tấm giữ và ảnh yêu thích', () {
    final selection = DuplicateSelection()
      ..setGroups([
        [
          photo('a', isFavorite: true),
          photo('b', isFavorite: true, width: 200),
          photo('c'),
        ],
      ]);
    expect(selection.groups.single.suggested.id, 'b');
    expect(selectedIds(selection), ['c']);
  });

  test('chạm để đổi giữ/xóa: giữ nhiều tấm hoặc xóa hết đều được', () {
    final a = photo('a', width: 200);
    final b = photo('b');
    final c = photo('c');
    final selection = DuplicateSelection()
      ..setGroups([
        [a, b, c],
      ]);
    final group = selection.groups.single;

    selection.toggle(group, b);
    expect(selectedIds(selection), ['c']);
    selection.toggle(group, c);
    expect(selectedIds(selection), isEmpty);
    selection.toggle(group, a);
    expect(selectedIds(selection), ['a']);
    selection
      ..toggle(group, b)
      ..toggle(group, c);
    expect(selectedIds(selection), ['a', 'b', 'c']);
    expect(selection.isAllSelected(group), isTrue);
  });

  test('chọn xóa hết gồm cả ảnh yêu thích, bỏ chọn lại được', () {
    final favorite = photo('fav', isFavorite: true);
    final selection = DuplicateSelection()
      ..setGroups([
        [favorite, photo('b')],
      ]);
    final group = selection.groups.single;
    expect(selectedIds(selection), ['b']);
    selection.selectAll(group);
    expect(selectedIds(selection), ['fav', 'b']);
    selection.toggle(group, favorite);
    expect(selectedIds(selection), ['b']);
  });

  test('gom nhóm lại vẫn nhớ lựa chọn của người dùng', () {
    final a = photo('a', width: 300);
    final b = photo('b', width: 200);
    final c = photo('c');
    final d = photo('d');
    final selection = DuplicateSelection()
      ..setGroups([
        [a, b, c],
      ]);
    selection.toggle(selection.groups.single, c);
    expect(selectedIds(selection), ['b']);

    selection.setGroups([
      [a, b, c, d],
    ]);
    expect(selectedIds(selection), ['b', 'd']);
  });

  test('ảnh lạ nhập vào nhóm đã chọn xóa hết thì không bị xóa theo', () {
    final a = photo('a', width: 300);
    final b = photo('b');
    final selection = DuplicateSelection()
      ..setGroups([
        [a, b],
      ]);
    selection.selectAll(selection.groups.single);

    selection.setGroups([
      [a, b, photo('c')],
    ]);
    expect(selectedIds(selection), ['a', 'b']);
  });

  group('bỏ ảnh đã xóa', () {
    late DuplicateSelection selection;
    final a = photo('a', width: 200);
    final b = photo('b');
    final c = photo('c');
    final x = photo('x', width: 200);
    final y = photo('y');
    final z = photo('z');

    setUp(() {
      selection = DuplicateSelection()
        ..setGroups([
          [a, b, c],
          [x, y, z],
        ]);
      // Lựa chọn riêng ở nhóm thứ hai phải được giữ nguyên.
      selection.toggle(selection.groups[1], z);
    });

    test('xóa hết ảnh đang chọn thì bỏ cả nhóm', () {
      final second = selection.groups[1];
      selection.removeDeleted({'b', 'c'});

      expect(selection.groups, hasLength(1));
      expect(identical(selection.groups.single, second), isTrue);
      expect(selectedIds(selection), ['y']);
    });

    test('nhóm còn ảnh yêu thích được giữ lại vẫn bị bỏ khi đã xóa xong', () {
      final sel = DuplicateSelection()
        ..setGroups([
          [
            photo('fav1', isFavorite: true),
            photo('fav2', width: 50, isFavorite: true),
            photo('dup', width: 10),
          ],
        ]);
      expect(selectedIds(sel), ['dup']);
      sel.removeDeleted({'dup'});
      expect(sel.groups, isEmpty);
    });

    test('chỉ xóa được một phần thì chỉ bỏ ảnh đã xóa', () {
      selection.removeDeleted({'b'});

      expect([for (final p in selection.groups[0].photos) p.id], ['a', 'c']);
      expect(selection.groups[0].suggested.id, 'a');
      expect(selectedIds(selection), ['c', 'y']);
    });
  });

  test('nhóm chỉ gồm ảnh đã quyết định giữ thì không hiện lại', () {
    final selection = DuplicateSelection()
      ..setGroups(
        [
          [photo('a'), photo('b')],
          [photo('c'), photo('d')],
        ],
        decidedIds: {'a', 'b', 'c'},
      );
    expect(selection.groups, hasLength(1));
    expect([for (final p in selection.groups.single.photos) p.id], ['c', 'd']);
  });
}
