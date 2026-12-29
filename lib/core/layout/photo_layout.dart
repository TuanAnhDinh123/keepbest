import 'dart:math' as math;

/// Tỉ lệ rộng / cao nhỏ nhất và lớn nhất của một ô ảnh. Ảnh dài hơn (ảnh toàn
/// cảnh, ảnh chụp màn hình cuộn) thì bị cắt bớt hai đầu để không vỡ bố cục.
const double minTileRatio = 0.45;
const double maxTileRatio = 2.4;

/// Tấm lớn chỉ đứng cạnh các tấm nhỏ khi tỉ lệ dưới mức này, ảnh ngang hơn thì
/// nằm riêng một hàng.
const double _sideBySideMaxRatio = 1.2;

/// Bề rộng tối thiểu của cột ảnh nhỏ, so với cả nhóm.
const double _minSideShare = 0.2;

/// Ô hẹp hơn mức này (dp) thì khó bấm, nên tránh khi còn cách xếp khác.
const double _minTileWidth = 56;

/// Vị trí và kích thước của một ô ảnh.
typedef TileBox = ({double left, double top, double width, double height});

/// Một hàng ảnh cao bằng nhau. [start] là vị trí của ảnh đầu hàng trong danh
/// sách, [widths] là bề rộng của từng ảnh.
typedef PhotoRow = ({int start, double height, List<double> widths});

/// Tỉ lệ rộng / cao để hiển thị. Không rõ kích thước thì coi là ảnh vuông.
double tileRatio(int width, int height) => width <= 0 || height <= 0
    ? 1
    : (width / height).clamp(minTileRatio, maxTileRatio);

/// Xếp các ảnh thành từng hàng lấp kín [width], ảnh giữ đúng tỉ lệ.
///
/// Mỗi ô có diện tích xấp xỉ [tileSize] × [tileSize], nên ảnh dọc được xếp vào
/// hàng cao hơn ảnh ngang. Hàng cuối thiếu ảnh thì không kéo giãn.
List<PhotoRow> layoutRows(
  List<double> ratios, {
  required double width,
  required double gap,
  required double tileSize,
}) {
  if (ratios.isEmpty) return const [];
  final average = ratios.reduce((a, b) => a + b) / ratios.length;
  final target = tileSize / math.sqrt(average);
  final rows = <PhotoRow>[];
  var start = 0;
  while (start < ratios.length) {
    var end = start + 1;
    var height = _rowHeight(ratios.sublist(start, end), width, gap);
    while (height > target && end < ratios.length) {
      final next = _rowHeight(ratios.sublist(start, end + 1), width, gap);
      // Thêm một ảnh mà hàng thấp quá thì để ảnh đó sang hàng sau.
      if (next < target && target / next > height / target) break;
      // Ảnh dọc đứng cạnh ảnh rất ngang dễ bị hẹp quá.
      final narrowest = ratios.sublist(start, end + 1).reduce(math.min) * next;
      if (narrowest < _minTileWidth && height < target * 1.5) break;
      height = next;
      end++;
    }
    if (end == ratios.length) {
      height = math.min(
        height,
        rows.isEmpty ? target : math.min(target, rows.last.height),
      );
    }
    rows.add((
      start: start,
      height: height,
      widths: [for (final ratio in ratios.sublist(start, end)) ratio * height],
    ));
    start = end;
  }
  return rows;
}

/// Xếp một nhóm ảnh giống nhau, tấm ở vị trí [hero] là ảnh lớn.
///
/// - Ảnh dọc: tấm lớn bên trái, hai (hoặc ba) tấm nhỏ xếp chồng bên phải.
/// - Ảnh ngang: tấm lớn chiếm cả hàng đầu, các tấm khác ở dưới.
/// - Hai ảnh, hoặc tấm lớn sẽ cao quá [maxHeight]: xếp thành hàng đều.
///
/// Trả về ô của từng ảnh, cùng thứ tự với [ratios], và chiều cao cả nhóm.
({List<TileBox> boxes, double height}) layoutGroup(
  List<double> ratios, {
  required int hero,
  required double width,
  required double gap,
  required double maxHeight,
}) {
  final order = [
    hero,
    for (var i = 0; i < ratios.length; i++)
      if (i != hero) i,
  ];
  final boxes = List<TileBox>.filled(ratios.length, (
    left: 0,
    top: 0,
    width: 0,
    height: 0,
  ));

  var placed = 0;
  var top = 0.0;
  if (ratios.length > 2) {
    final heroRatio = ratios[hero];
    if (heroRatio < _sideBySideMaxRatio) {
      // Bốn ảnh thì xếp cả ba tấm nhỏ bên cạnh, để không lẻ một tấm ở dưới.
      final side = order.sublist(1, ratios.length == 4 ? 4 : 3);
      // Chọn bề rộng cột nhỏ sao cho cột đó cao đúng bằng tấm lớn.
      final gaps = gap * (side.length - 1);
      final stack = side.fold(0.0, (sum, i) => sum + 1 / ratios[i]);
      final sideWidth =
          (width - gap - gaps * heroRatio) / (1 + heroRatio * stack);
      final heroWidth = width - gap - sideWidth;
      final height = heroWidth / heroRatio;
      if (height <= maxHeight &&
          sideWidth >= width * _minSideShare &&
          sideWidth <= heroWidth) {
        boxes[hero] = (left: 0, top: 0, width: heroWidth, height: height);
        var sideTop = 0.0;
        for (final i in side) {
          final sideHeight = sideWidth / ratios[i];
          boxes[i] = (
            left: heroWidth + gap,
            top: sideTop,
            width: sideWidth,
            height: sideHeight,
          );
          sideTop += sideHeight + gap;
        }
        placed = 1 + side.length;
        top = height + gap;
      }
    } else if (width / heroRatio <= maxHeight) {
      final height = width / heroRatio;
      boxes[hero] = (left: 0, top: 0, width: width, height: height);
      placed = 1;
      top = height + gap;
    }
  }

  // Các ảnh còn lại chia đều vào các hàng, để không hàng nào lẻ một tấm.
  final rest = order.sublist(placed);
  if (rest.isNotEmpty) {
    final average = rest.fold(0.0, (sum, i) => sum + ratios[i]) / rest.length;
    final perRow = average < 0.9 ? 4 : 3;
    double heightOf(List<int> items) => math.min(
      maxHeight,
      _rowHeight([for (final i in items) ratios[i]], width, gap),
    );
    var rows = _splitEvenly(rest, (rest.length / perRow).ceil());
    // Có ô hẹp quá thì chia thêm hàng, nhưng mỗi hàng vẫn từ hai ảnh.
    while (rows.length < rest.length ~/ 2 &&
        rows.any(
          (items) =>
              items.any((i) => ratios[i] * heightOf(items) < _minTileWidth),
        )) {
      rows = _splitEvenly(rest, rows.length + 1);
    }
    for (final items in rows) {
      final height = heightOf(items);
      var left = 0.0;
      for (final i in items) {
        final tileWidth = ratios[i] * height;
        boxes[i] = (left: left, top: top, width: tileWidth, height: height);
        left += tileWidth + gap;
      }
      top += height + gap;
    }
  }
  return (boxes: boxes, height: math.max(0, top - gap));
}

/// Chia [items] thành [rowCount] hàng, số ảnh mỗi hàng chênh nhau nhiều nhất một.
List<List<int>> _splitEvenly(List<int> items, int rowCount) {
  final rows = <List<int>>[];
  var start = 0;
  for (var row = 0; row < rowCount; row++) {
    final count = ((items.length - start) / (rowCount - row)).ceil();
    rows.add(items.sublist(start, start + count));
    start += count;
  }
  return rows;
}

/// Chiều cao để các ảnh lấp vừa kín một hàng.
double _rowHeight(List<double> ratios, double width, double gap) =>
    (width - gap * (ratios.length - 1)) / ratios.reduce((a, b) => a + b);
