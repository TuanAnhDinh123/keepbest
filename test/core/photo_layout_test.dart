import 'package:flutter_test/flutter_test.dart';
import 'package:keepbest/core/layout/photo_layout.dart';

const width = 338.0;
const gap = 6.0;

({List<TileBox> boxes, double height}) group(
  List<double> ratios, {
  int hero = 0,
}) => layoutGroup(
  ratios,
  hero: hero,
  width: width,
  gap: gap,
  maxHeight: width * 1.35,
);

double area(TileBox box) => box.width * box.height;

void main() {
  groupTests();
  rowTests();
  test('tỉ lệ: ảnh quá dài bị giới hạn, không rõ kích thước là ảnh vuông', () {
    expect(tileRatio(400, 300), closeTo(4 / 3, 1e-9));
    expect(tileRatio(9000, 1000), maxTileRatio);
    expect(tileRatio(1000, 9000), minTileRatio);
    expect(tileRatio(0, 0), 1);
  });
}

void groupTests() {
  test('ba ảnh dọc: tấm lớn bên trái, hai tấm nhỏ cao bằng tấm lớn', () {
    final (:boxes, :height) = group([0.75, 0.75, 0.75], hero: 1);
    expect(boxes[1].left, 0);
    expect(boxes[1].height, closeTo(height, 1e-6));
    expect(boxes[0].left, closeTo(boxes[1].width + gap, 1e-6));
    expect(boxes[2].top + boxes[2].height, closeTo(height, 1e-6));
    expect(area(boxes[1]), greaterThan(area(boxes[0]) * 3));
  });

  test('ba ảnh ngang: tấm lớn chiếm cả hàng đầu', () {
    final (:boxes, :height) = group([4 / 3, 4 / 3, 4 / 3], hero: 2);
    expect(boxes[2].width, width);
    expect(boxes[0].top, closeTo(boxes[2].height + gap, 1e-6));
    expect(boxes[0].top, boxes[1].top);
    expect(boxes[1].left + boxes[1].width, closeTo(width, 1e-6));
    expect(boxes[1].top + boxes[1].height, closeTo(height, 1e-6));
  });

  test('hai ảnh: nằm cạnh nhau, tấm nên giữ đứng trước', () {
    final (:boxes, height: _) = group([0.75, 0.75], hero: 1);
    expect(boxes[1].left, 0);
    expect(boxes[0].left, greaterThan(0));
    expect(boxes[0].height, closeTo(boxes[1].height, 1e-6));
  });

  test('mọi cỡ nhóm: đúng tỉ lệ, không chồng nhau, không tràn', () {
    final kinds = [
      [0.45],
      [0.5625],
      [0.75],
      [1.0],
      [4 / 3],
      [2.4],
      [0.75, 4 / 3],
      [2.4, 0.45, 1.0],
    ];
    for (final kind in kinds) {
      for (var count = 1; count <= 14; count++) {
        final ratios = [for (var i = 0; i < count; i++) kind[i % kind.length]];
        for (final hero in {0, count - 1}) {
          final (:boxes, :height) = group(ratios, hero: hero);
          final reason = '$kind × $count, tấm lớn $hero';
          for (final (i, a) in boxes.indexed) {
            expect(
              a.width / a.height,
              closeTo(ratios[i], 1e-6),
              reason: reason,
            );
            expect(a.left + a.width, lessThan(width + 1e-6), reason: reason);
            expect(a.top + a.height, lessThan(height + 1e-6), reason: reason);
            // Trộn ảnh toàn cảnh với ảnh rất cao là trường hợp hẹp nhất.
            expect(a.width, greaterThan(36), reason: reason);
            for (final b in boxes.skip(i + 1)) {
              final apart =
                  a.left + a.width < b.left + 1e-6 ||
                  b.left + b.width < a.left + 1e-6 ||
                  a.top + a.height < b.top + 1e-6 ||
                  b.top + b.height < a.top + 1e-6;
              expect(apart, isTrue, reason: reason);
            }
          }
        }
      }
    }
  });
}

void rowTests() {
  List<PhotoRow> layout(List<double> ratios) =>
      layoutRows(ratios, width: 376, gap: gap, tileSize: 140);

  double rowWidth(PhotoRow row) =>
      row.widths.reduce((a, b) => a + b) + gap * (row.widths.length - 1);

  test('ngang dọc xen kẽ: đủ ảnh, đúng thứ tự, mọi hàng trừ hàng cuối kín', () {
    const some = [4 / 3, 0.75, 0.5625, 1.0, 2.0, 0.75, 4 / 3, 0.75];
    final result = layout([...some, ...some, ...some]);
    var next = 0;
    for (final row in result) {
      expect(row.start, next);
      next += row.widths.length;
    }
    expect(next, some.length * 3);
    for (final row in result.take(result.length - 1)) {
      expect(rowWidth(row), closeTo(376, 1e-6));
      expect(row.height, inInclusiveRange(85, 230));
    }
    expect(rowWidth(result.last), lessThan(376 + 1e-6));
  });

  test('ảnh vuông: ba tấm một hàng, hàng cuối lẻ không bị kéo to', () {
    final result = layout([1, 1, 1, 1]);
    expect([for (final row in result) row.widths.length], [3, 1]);
    expect(result.last.height, result.first.height);
  });

  test('ảnh chụp màn hình rất cao vẫn đủ rộng để xem', () {
    final result = layout(List.filled(12, 0.45));
    expect(result.first.widths.first, greaterThan(80));
  });

  test('không có ảnh thì không có hàng nào', () {
    expect(layout([]), isEmpty);
  });
}
