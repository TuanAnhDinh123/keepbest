import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:keepbest/core/transfer/pc_share.dart';
import 'package:keepbest/core/videos/video_info.dart';
import 'package:keepbest/data/pc_transfer.dart';
import 'package:keepbest/data/video_library.dart';
import 'package:keepbest/features/transfer/pc_services.dart';

/// Một lượt chép clip sang PC. Lớp này không xóa gì, chỉ cho biết clip nào đã
/// có bản giống hệt trên PC.
class TransferController extends ChangeNotifier {
  TransferController(this.services, this.library, this.share, this.videos);

  final PcServices services;
  final VideoLibrary library;
  final PcShare share;
  final List<VideoInfo> videos;

  final _cancel = Completer<void>();
  final List<VideoInfo> _copied = [];
  final Set<TransferError> _errors = {};
  TransferProgress? _progress;
  int _position = 0;
  bool _running = false;
  bool _hasLocation = true;
  bool _disposed = false;

  bool get running => _running;
  bool get stopping => _running && _cancel.isCompleted;
  bool get hasLocation => _hasLocation;

  /// Clip đang chép là clip thứ mấy, tính từ 1. `0` nếu chưa bắt đầu.
  int get position => _position;
  TransferProgress? get progress => _progress;

  /// Các clip đã đọc lại trên PC và khớp với bản gốc.
  List<VideoInfo> get copied => List.unmodifiable(_copied);
  int get notCopiedCount => videos.length - _copied.length;
  Set<TransferError> get errors => Set.unmodifiable(_errors);

  Future<void> start() async {
    if (_running) return;
    _running = true;
    _notify();
    try {
      _hasLocation = await services.device.requestMediaLocation();
      await services.device.keepScreenOn(true);
      final sending = <VideoInfo>[];
      final paths = <String>[];
      for (final video in videos) {
        final path = await _pathOf(video);
        if (path == null) {
          _errors.add(TransferError.unreadable);
        } else {
          sending.add(video);
          paths.add(path);
        }
      }
      if (paths.isEmpty || _cancel.isCompleted) return;
      final events = services.transfer.send(
        share,
        paths,
        cancelled: _cancel.future,
      );
      await for (final event in events) {
        final video = sending[event.index];
        switch (event) {
          case TransferProgress():
            _position = videos.indexOf(video) + 1;
            _progress = event;
          case ClipCopied():
            _copied.add(video);
          case ClipFailed(:final error):
            _errors.add(error);
        }
        _notify();
      }
    } on TransferException catch (error) {
      debugPrint('Ngừng chép sang PC: $error');
      _errors.add(error.error);
    } catch (error, stack) {
      debugPrint('Lỗi khi chép sang PC: $error\n$stack');
      _errors.add(TransferError.other);
    } finally {
      await services.device.keepScreenOn(false);
      _running = false;
      _notify();
    }
  }

  void stop() {
    if (!_cancel.isCompleted) _cancel.complete();
    _notify();
  }

  Future<String?> _pathOf(VideoInfo video) async {
    if (!video.isLocal) return null;
    try {
      return await library.originalPath(video.id);
    } catch (error) {
      debugPrint('Không lấy được file của clip ${video.id}: $error');
      return null;
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    stop();
    super.dispose();
  }
}
