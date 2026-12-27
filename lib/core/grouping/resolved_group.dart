/// Quyết định vừa xong cho một nhóm: ảnh nào được giữ, ảnh nào đã xóa.
class GroupResolution {
  const GroupResolution({required this.keptIds, this.deletedIds = const {}});

  final Set<String> keptIds;
  final Set<String> deletedIds;
}

/// Một nhóm người dùng đã xử lý xong.
class ResolvedGroup {
  const ResolvedGroup({
    required this.id,
    required this.resolvedAt,
    required this.keptIds,
    required this.deletedCount,
  });

  final int id;
  final DateTime resolvedAt;

  /// Id các ảnh được giữ lại, rỗng nếu đã xóa hết cả nhóm.
  final Set<String> keptIds;
  final int deletedCount;
}

/// Gộp quyết định mới với các nhóm cũ có chung ảnh, để mỗi ảnh chỉ nằm trong
/// một nhóm đã xử lý. Ví dụ: nhóm cũ hiện lại vì có ảnh mới, rồi được xử lý
/// thêm lần nữa.
({Set<String> keptIds, int deletedCount}) mergeResolution(
  Iterable<ResolvedGroup> overlapping,
  GroupResolution resolution,
) {
  return (
    keptIds: {
      for (final group in overlapping) ...group.keptIds,
      ...resolution.keptIds,
    }.difference(resolution.deletedIds),
    deletedCount: overlapping.fold(
      resolution.deletedIds.length,
      (total, group) => total + group.deletedCount,
    ),
  );
}
