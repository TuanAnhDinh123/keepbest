import 'package:keepbest/core/photo_info.dart';
import 'package:keepbest/core/scoring/choose_keeper.dart';

/// Một nhóm ảnh giống nhau cùng tấm được giữ lại.
class DuplicateGroup {
  const DuplicateGroup(this.photos, this.keeper);

  final List<PhotoInfo> photos;
  final PhotoInfo keeper;
}

/// Theo dõi ảnh nào được giữ và ảnh nào được chọn để xóa.
///
/// Mỗi nhóm luôn còn ít nhất một tấm giữ lại. Lựa chọn của người dùng được nhớ
/// khi gom nhóm lại (ví dụ khi kéo thanh ngưỡng).
class DuplicateSelection {
  List<DuplicateGroup> _groups = const [];

  final Set<String> _chosenKeepers = {};
  final Set<String> _unselected = {};
  final Set<String> _selected = {};

  List<DuplicateGroup> get groups => _groups;

  void setGroups(List<List<PhotoInfo>> groups) {
    _groups = [
      for (final photos in groups) DuplicateGroup(photos, _keeperOf(photos)),
    ];
  }

  /// Ảnh có đang được chọn để xóa không.
  bool isSelected(DuplicateGroup group, PhotoInfo photo) {
    if (photo.id == group.keeper.id) return false;
    if (_selected.contains(photo.id)) return true;
    // Ảnh yêu thích và ảnh người dùng từng muốn giữ không bao giờ chọn sẵn.
    return !photo.isFavorite &&
        !_unselected.contains(photo.id) &&
        !_chosenKeepers.contains(photo.id);
  }

  /// Chọn hoặc bỏ chọn một ảnh. Tấm giữ lại thì không chọn để xóa được.
  void toggle(DuplicateGroup group, PhotoInfo photo) {
    if (photo.id == group.keeper.id) return;
    if (isSelected(group, photo)) {
      _selected.remove(photo.id);
      _unselected.add(photo.id);
    } else {
      _unselected.remove(photo.id);
      _chosenKeepers.remove(photo.id);
      _selected.add(photo.id);
    }
  }

  /// Đổi tấm giữ lại của nhóm. Tấm giữ cũ trở về trạng thái mặc định.
  void setKeeper(DuplicateGroup group, PhotoInfo photo) {
    _chosenKeepers.removeAll(group.photos.map((p) => p.id));
    _chosenKeepers.add(photo.id);
    _selected.remove(photo.id);
    _unselected.remove(photo.id);
    _groups = [
      for (final g in _groups)
        identical(g, group) ? DuplicateGroup(g.photos, photo) : g,
    ];
  }

  List<PhotoInfo> get selectedPhotos => [
    for (final group in _groups) ...selectedIn(group),
  ];

  /// Các ảnh đang được chọn để xóa trong một nhóm.
  List<PhotoInfo> selectedIn(DuplicateGroup group) => [
    for (final photo in group.photos)
      if (isSelected(group, photo)) photo,
  ];

  /// Bỏ các ảnh đã bị xóa khỏi danh sách mà không gom nhóm lại, để các nhóm
  /// khác và lựa chọn trong đó giữ nguyên.
  ///
  /// - Nhóm đã xóa hết các ảnh được chọn thì bỏ khỏi danh sách.
  /// - Nhóm chỉ xóa được một phần thì chỉ bỏ những ảnh đã thực sự bị xóa.
  void removeDeleted(Set<String> deletedIds) {
    _groups = [
      for (final group in _groups) ?_withoutDeleted(group, deletedIds),
    ];
  }

  DuplicateGroup? _withoutDeleted(
    DuplicateGroup group,
    Set<String> deletedIds,
  ) {
    final remaining = [
      for (final photo in group.photos)
        if (!deletedIds.contains(photo.id)) photo,
    ];
    if (remaining.length == group.photos.length) return group;
    if (remaining.length < 2) return null;
    final keeper = remaining.any((p) => p.id == group.keeper.id)
        ? group.keeper
        : _keeperOf(remaining);
    final updated = DuplicateGroup(remaining, keeper);
    return selectedIn(updated).isEmpty ? null : updated;
  }

  PhotoInfo _keeperOf(List<PhotoInfo> photos) {
    final chosen = photos.where((p) => _chosenKeepers.contains(p.id));
    return chooseKeeper(chosen.isEmpty ? photos : chosen);
  }
}
