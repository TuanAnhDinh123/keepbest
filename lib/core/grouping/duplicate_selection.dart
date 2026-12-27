import 'package:keepbest/core/grouping/resolved_group.dart';
import 'package:keepbest/core/photo_info.dart';
import 'package:keepbest/core/scoring/choose_keeper.dart';

/// Một nhóm ảnh giống nhau cùng tấm được đề xuất giữ lại.
class DuplicateGroup {
  const DuplicateGroup(
    this.photos, {
    required this.suggested,
    this.keptByDefault,
    this.deletedIds = const {},
  });

  final List<PhotoInfo> photos;

  /// Tấm app đề xuất giữ. Người dùng vẫn có thể chọn xóa tấm này.
  final PhotoInfo suggested;

  /// Tấm được giữ khi người dùng chưa quyết định gì về nó. `null` nếu người
  /// dùng đã tự chọn tấm giữ, hoặc đã tự chọn xóa hết.
  final PhotoInfo? keptByDefault;

  /// Các ảnh của nhóm đã bị xóa ở lần xóa chỉ thành công một phần.
  final Set<String> deletedIds;
}

/// Theo dõi ảnh nào được giữ và ảnh nào được chọn để xóa.
///
/// Người dùng có thể giữ bao nhiêu tấm tùy ý, kể cả không giữ tấm nào. Lựa chọn
/// được nhớ khi gom nhóm lại (ví dụ khi kéo thanh ngưỡng).
class DuplicateSelection {
  List<DuplicateGroup> _groups = const [];
  Set<String> _decidedIds = const {};

  /// Lựa chọn của người dùng theo id ảnh: `true` là xóa, `false` là giữ.
  final Map<String, bool> _choices = {};

  List<DuplicateGroup> get groups => _groups;

  /// [decidedIds] là các ảnh đã được quyết định giữ ở lần xử lý trước. Nhóm chỉ
  /// gồm những ảnh này thì bỏ qua; nhóm có thêm ảnh mới thì hiện lại.
  void setGroups(
    List<List<PhotoInfo>> groups, {
    Set<String> decidedIds = const {},
  }) {
    _decidedIds = decidedIds;
    _groups = [
      for (final photos in groups)
        if (!photos.every(wasKept))
          DuplicateGroup(
            photos,
            suggested: chooseKeeper(photos),
            keptByDefault: _keptByDefault(photos),
          ),
    ];
  }

  /// Ảnh đã được quyết định giữ ở lần xử lý trước.
  bool wasKept(PhotoInfo photo) => _decidedIds.contains(photo.id);

  /// Ảnh mới xuất hiện trong một nhóm có ảnh đã được quyết định giữ.
  bool isNew(DuplicateGroup group, PhotoInfo photo) =>
      !wasKept(photo) && group.photos.any(wasKept);

  /// Ảnh có đang được chọn để xóa không.
  bool isSelected(DuplicateGroup group, PhotoInfo photo) {
    // Ảnh yêu thích và ảnh đã quyết định giữ không bao giờ chọn sẵn.
    return _choices[photo.id] ??
        (!photo.isFavorite &&
            !wasKept(photo) &&
            photo.id != group.keptByDefault?.id);
  }

  /// Đổi một ảnh giữa giữ và xóa.
  void toggle(DuplicateGroup group, PhotoInfo photo) {
    // Nhớ cả những tấm đang được giữ, để khi gom nhóm lại chúng không bị
    // chuyển thành chọn xóa.
    for (final other in group.photos) {
      if (!isSelected(group, other)) _choices[other.id] = false;
    }
    _choices[photo.id] = !isSelected(group, photo);
  }

  /// Chọn xóa mọi ảnh trong nhóm, kể cả ảnh yêu thích.
  void selectAll(DuplicateGroup group) {
    for (final photo in group.photos) {
      _choices[photo.id] = true;
    }
  }

  List<PhotoInfo> get selectedPhotos => [
    for (final group in _groups) ...selectedIn(group),
  ];

  /// Các ảnh đang được chọn để xóa trong một nhóm.
  List<PhotoInfo> selectedIn(DuplicateGroup group) => [
    for (final photo in group.photos)
      if (isSelected(group, photo)) photo,
  ];

  /// Nhóm không còn tấm nào được giữ.
  bool isAllSelected(DuplicateGroup group) =>
      group.photos.every((photo) => isSelected(group, photo));

  /// Bỏ một nhóm đã xử lý xong khỏi danh sách.
  void removeGroup(DuplicateGroup group) {
    _groups = [
      for (final other in _groups)
        if (!identical(other, group)) other,
    ];
    _forget(group);
  }

  /// Bỏ các ảnh đã bị xóa khỏi danh sách mà không gom nhóm lại, để các nhóm
  /// khác và lựa chọn trong đó giữ nguyên.
  ///
  /// - Nhóm đã xóa hết các ảnh được chọn thì bỏ khỏi danh sách và có trong kết
  ///   quả trả về.
  /// - Nhóm chỉ xóa được một phần thì ở lại, chỉ bỏ những ảnh đã bị xóa.
  List<GroupResolution> removeDeleted(Set<String> deletedIds) {
    final remainingGroups = <DuplicateGroup>[];
    final resolutions = <GroupResolution>[];
    final finished = <DuplicateGroup>[];
    for (final group in _groups) {
      final remaining = [
        for (final photo in group.photos)
          if (!deletedIds.contains(photo.id)) photo,
      ];
      if (remaining.length == group.photos.length) {
        remainingGroups.add(group);
        continue;
      }
      final allDeletedIds = {
        ...group.deletedIds,
        for (final photo in group.photos)
          if (deletedIds.contains(photo.id)) photo.id,
      };
      if (remaining.any((photo) => isSelected(group, photo))) {
        remainingGroups.add(
          DuplicateGroup(
            remaining,
            suggested: remaining.contains(group.suggested)
                ? group.suggested
                : chooseKeeper(remaining),
            keptByDefault: group.keptByDefault,
            deletedIds: allDeletedIds,
          ),
        );
      } else {
        finished.add(group);
        resolutions.add(
          GroupResolution(
            keptIds: {for (final photo in remaining) photo.id},
            deletedIds: allDeletedIds,
          ),
        );
      }
    }
    _groups = remainingGroups;
    finished.forEach(_forget);
    return resolutions;
  }

  /// Nhóm đã xử lý mà được đưa lại thì bắt đầu từ đề xuất ban đầu.
  void _forget(DuplicateGroup group) {
    for (final photo in group.photos) {
      _choices.remove(photo.id);
    }
  }

  PhotoInfo? _keptByDefault(List<PhotoInfo> photos) {
    if (photos.any((p) => _choices[p.id] == false)) return null;
    // Không lấy tấm người dùng đã chọn xóa, nếu không thì ảnh mới vào nhóm sẽ
    // bị chọn xóa theo dù người dùng chưa xem.
    final undecided = photos.where((p) => _choices[p.id] == null);
    return undecided.isEmpty ? null : chooseKeeper(undecided);
  }
}
