import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:keepbest/core/transfer/pc_share.dart';

/// Nơi nhớ thông tin PC để lần sau không phải nhập lại.
abstract interface class PcShareStore {
  /// `null` nếu chưa lưu hoặc không đọc được.
  Future<PcShare?> load();

  Future<void> save(PcShare share);
}

/// Mã hóa bằng khóa do điện thoại giữ (Android Keystore), vì có mật khẩu.
class SecurePcShareStore implements PcShareStore {
  static const _key = 'pc_share';

  final _storage = const FlutterSecureStorage();

  @override
  Future<PcShare?> load() async {
    try {
      final saved = await _storage.read(key: _key);
      return saved == null ? null : PcShare.fromJson(jsonDecode(saved));
    } catch (error) {
      debugPrint('Không đọc được thông tin PC đã lưu: $error');
      return null;
    }
  }

  @override
  Future<void> save(PcShare share) =>
      _storage.write(key: _key, value: jsonEncode(share.toJson()));
}
