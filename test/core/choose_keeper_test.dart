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

/// Gom [photos] thành một nhóm, kiểm tra tấm giữ và các ảnh được chọn sẵn để xóa.
void expectSuggestion(
  List<PhotoInfo> photos, {
  required String keeper,
  required List<String> selected,
}) {
  final selection = DuplicateSelection()..setGroups([photos]);
  expect(selection.groups.single.suggested.id, keeper);
  expect([for (final p in selection.selectedPhotos) p.id], selected);
}

void main() {
  group('ưu tiên giữ ảnh yêu thích', () {
    test('không có ảnh yêu thích: giữ ảnh độ phân giải cao, rồi nặng hơn', () {
      final photos = [
        photo('small', width: 50, fileSize: 9000),
        photo('large', width: 200),
        photo('largeHeavy', width: 200, fileSize: 2000),
      ];

      expect(chooseKeeper(photos).id, 'largeHeavy');
      expectSuggestion(
        photos,
        keeper: 'largeHeavy',
        selected: ['small', 'large'],
      );
    });

    test('có một ảnh yêu thích: giữ ảnh đó dù kém nét và nhẹ hơn', () {
      final photos = [
        photo('large', width: 400, fileSize: 9000),
        photo('favorite', width: 10, fileSize: 10, isFavorite: true),
        photo('medium', width: 200),
      ];

      expect(chooseKeeper(photos).id, 'favorite');
      expectSuggestion(
        photos,
        keeper: 'favorite',
        selected: ['large', 'medium'],
      );
    });

    test('có nhiều ảnh yêu thích: chọn trong số đó theo logic cũ, '
        'không chọn sẵn ảnh yêu thích nào để xóa', () {
      final photos = [
        photo('large', width: 400),
        photo('favSmall', width: 50, isFavorite: true),
        photo('favLarge', width: 200, isFavorite: true),
        photo('favLargeLight', width: 200, fileSize: 500, isFavorite: true),
        photo('other'),
      ];

      expect(chooseKeeper(photos).id, 'favLarge');
      expectSuggestion(
        photos,
        keeper: 'favLarge',
        selected: ['large', 'other'],
      );
    });
  });
}
