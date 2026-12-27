import 'dart:typed_data';

import 'package:keepbest/core/grouping/union_find.dart';
import 'package:keepbest/core/hashing/dhash.dart';
import 'package:keepbest/core/photo_info.dart';

const int defaultHammingThreshold = 8;
const Duration defaultTimeWindow = Duration(minutes: 5);

/// Gom các ảnh trùng hoặc gần giống, chỉ trả về nhóm có từ 2 ảnh trở lên.
///
/// - Ảnh gần giống: chụp cách nhau không quá [timeWindow] và dấu vân tay khác
///   nhau không quá [threshold] bit.
/// - Ảnh trùng y hệt (cùng dấu vân tay, kích thước và dung lượng): so trên toàn
///   bộ danh sách, bất kể thời gian chụp.
///
/// Nhóm có ảnh mới nhất đứng trước, ảnh mới nhất trong nhóm đứng trước.
///
/// Thường chỉ so vài ảnh cạnh nhau. Trường hợp xấu nhất là cả thư viện có cùng
/// thời điểm (ví dụ vừa chép sang máy mới), khi đó vẫn phải so từng cặp, nên
/// vòng lặp trong chỉ dùng mảng số và phép đếm bit nhanh.
List<List<PhotoInfo>> groupSimilarPhotos(
  List<PhotoInfo> photos, {
  int threshold = defaultHammingThreshold,
  Duration timeWindow = defaultTimeWindow,
}) {
  final sorted = photos.where((photo) => photo.hash != null).toList()
    ..sort((a, b) => b.takenAt.compareTo(a.takenAt));
  final sets = UnionFind(sorted.length);
  final hashes = Int64List.fromList([for (final p in sorted) p.hash!]);
  final times = Int64List.fromList([
    for (final p in sorted) p.takenAt.microsecondsSinceEpoch,
  ]);

  final firstByFingerprint = <(int, int, int, int), int>{};
  for (var i = 0; i < sorted.length; i++) {
    final photo = sorted[i];
    final hash = hashes[i];

    // Không biết dung lượng thì không đủ chắc chắn để coi là trùng y hệt.
    if (photo.fileSize > 0) {
      final key = (hash, photo.width, photo.height, photo.fileSize);
      sets.union(firstByFingerprint.putIfAbsent(key, () => i), i);
    }

    final oldest = times[i] - timeWindow.inMicroseconds;
    for (var j = i + 1; j < sorted.length && times[j] >= oldest; j++) {
      if (hammingDistance(hash, hashes[j]) <= threshold) sets.union(i, j);
    }
  }

  final groups = <int, List<PhotoInfo>>{};
  for (var i = 0; i < sorted.length; i++) {
    groups.putIfAbsent(sets.find(i), () => []).add(sorted[i]);
  }
  return groups.values.where((group) => group.length > 1).toList();
}
