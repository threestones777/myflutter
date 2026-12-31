import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 只有加密开关存入普通偏好。备份密码与 WebDAV 凭据使用各自的密钥。
class BackupSecurity {
  const BackupSecurity({
    this.preferences,
    this.channel = const MethodChannel('intaroado/backup'),
  });

  final SharedPreferences? preferences;
  final MethodChannel channel;
  static const _enabledKey = 'backup_encryption_enabled';

  Future<SharedPreferences> _prefs() async =>
      preferences ?? await SharedPreferences.getInstance();

  Future<bool> get enabled async =>
      (await _prefs()).getBool(_enabledKey) ?? true;

  Future<void> setEnabled(bool enabled) async {
    final prefs = await _prefs();
    if (!await prefs.setBool(_enabledKey, enabled)) {
      await prefs.reload();
      throw StateError('Could not save backup preferences');
    }
  }

  Future<String?> password() async {
    try {
      final value = await channel.invokeMethod<String>('getBackupPassword');
      return value == null || value.isEmpty ? null : value;
    } on PlatformException {
      // 设备密钥失效时仍可手动输入原密码。
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  Future<void> remember(String password) =>
      channel.invokeMethod<void>('setBackupPassword', {'password': password});

  Future<void> forget() => channel.invokeMethod<void>('clearBackupPassword');
}
