import 'package:flutter_test/flutter_test.dart';
import 'package:keepbest/core/grouping/group_photos.dart';
import 'package:keepbest/core/photo_info.dart';

final _start = DateTime(2026, 1, 1, 12);

PhotoInfo photo(
  String id, {
  required int? hash,
  Duration after = Duration.zero,
  int width = 100,
  int fileSize = 1000,
}) {
  return PhotoInfo(
    id: id,
    takenAt: _start.add(after),
    width: width,
    height: 100,
    fileSize: fileSize,
    hash: hash,
  );
}

List<Set<String>> idsOf(List<List<PhotoInfo>> groups) => [
  for (final group in groups) {for (final p in group) p.id},
];

void main() {
  const minute = Duration(minutes: 1);

  test('ngưỡng Hamming tính cả giá trị bằng ngưỡng', () {
    final photos = [
      photo('a', hash: 0),
      photo('b', hash: 0xFF, after: minute), // khác 8 bit
    ];
    expect(idsOf(groupSimilarPhotos(photos, threshold: 8)), [
      {'a', 'b'},
    ]);
    expect(groupSimilarPhotos(photos, threshold: 7), isEmpty);
  });

  test('cửa sổ thời gian tính cả đúng 5 phút, quá 5 phút thì không', () {
    final first = photo('a', hash: 0);
    expect(
      groupSimilarPhotos([first, photo('b', hash: 1, after: minute * 5)]),
      hasLength(1),
    );
    expect(
      groupSimilarPhotos([
        first,
        photo('b', hash: 1, after: const Duration(minutes: 5, seconds: 1)),
      ]),
      isEmpty,
    );
  });

  test('ảnh trùng y hệt được gom dù chụp cách xa nhau', () {
    const day = Duration(days: 30);
    final original = photo('a', hash: 42);
    expect(
      idsOf(groupSimilarPhotos([original, photo('b', hash: 42, after: day)])),
      [
        {'a', 'b'},
      ],
    );
    // Khác kích thước, khác dung lượng hoặc không rõ dung lượng thì không gom.
    expect(
      groupSimilarPhotos([
        original,
        photo('b', hash: 42, after: day, width: 50),
        photo('c', hash: 42, after: day * 2, fileSize: 999),
        photo('d', hash: 42, after: day * 3, fileSize: 0),
        photo('e', hash: 42, after: day * 4, fileSize: 0),
      ]),
      isEmpty,
    );
  });

  test('A giống B, B giống C thì cả ba chung một nhóm', () {
    final photos = [
      photo('a', hash: 0),
      photo('b', hash: 0xFF, after: minute),
      photo('c', hash: 0xFFFF, after: minute * 2), // khác A 16 bit
    ];
    expect(idsOf(groupSimilarPhotos(photos)), [
      {'a', 'b', 'c'},
    ]);
  });

  test('bỏ qua ảnh không tính được dấu vân tay', () {
    expect(
      groupSimilarPhotos([photo('a', hash: null), photo('b', hash: null)]),
      isEmpty,
    );
  });

  test('nhóm mới nhất đứng trước', () {
    const day = Duration(days: 1);
    final photos = [
      photo('old1', hash: 0),
      photo('old2', hash: 0),
      photo('new1', hash: -1, after: day),
      photo('new2', hash: -1, after: day),
    ];
    expect(idsOf(groupSimilarPhotos(photos)), [
      {'new1', 'new2'},
      {'old1', 'old2'},
    ]);
  });
}
