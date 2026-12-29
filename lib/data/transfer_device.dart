import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Những việc phải hỏi điện thoại khi chép clip.
abstract interface class TransferDevice {
  /// Xin quyền đọc vị trí quay. Không có quyền này thì Android xóa trắng vị trí
  /// trong dữ liệu app đọc được, nên bản chép cũng mất vị trí.
  Future<bool> requestMediaLocation();

  /// Giữ màn hình sáng, vì máy ngủ thì việc chép bị ngắt.
  Future<void> keepScreenOn(bool on);
}

/// Phần Android nằm ở `MainActivity.kt`.
class AndroidTransferDevice implements TransferDevice {
  static const _channel = MethodChannel('keepbest/transfer');

  @override
  Future<bool> requestMediaLocation() async {
    try {
      return await _channel.invokeMethod<bool>('requestMediaLocation') ?? false;
    } on PlatformException catch (error) {
      debugPrint('Không xin được quyền vị trí quay: $error');
      return false;
    }
  }

  @override
  Future<void> keepScreenOn(bool on) async {
    try {
      await _channel.invokeMethod<void>('keepScreenOn', on);
    } on PlatformException catch (error) {
      debugPrint('Không giữ được màn hình sáng: $error');
    }
  }
}
