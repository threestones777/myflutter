import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'backup_cipher.dart';
import 'backup_service.dart';

class WebDavResponse {
  const WebDavResponse({
    required this.statusCode,
    required this.bytes,
    required this.text,
  });

  final int statusCode;
  final Uint8List bytes;
  final String text;

  bool get isSuccess => statusCode >= 200 && statusCode < 300;
}

abstract class WebDavClient {
  Future<WebDavResponse> request(
    String method,
    Uri url, {
    Map<String, String>? headers,
    Uint8List? body,
  });
}

class HttpWebDavClient implements WebDavClient {
  HttpWebDavClient({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  @override
  Future<WebDavResponse> request(
    String method,
    Uri url, {
    Map<String, String>? headers,
    Uint8List? body,
  }) async {
    final request = http.Request(method, url);
    request.headers.addAll(headers ?? const <String, String>{});
    if (body != null) request.bodyBytes = body;
    final response = await _client.send(request);
    final bytes = await response.stream.toBytes();
    return WebDavResponse(
      statusCode: response.statusCode,
      bytes: bytes,
      text: method == 'PROPFIND'
          ? utf8.decode(bytes, allowMalformed: true)
          : '',
    );
  }
}

/// 坚果云应用密码的安全存储；Android 实现使用 Keystore AES-GCM 加密。
abstract class CloudCredentialStore {
  Future<String?> readPassword();
  Future<void> writePassword(String password);
  Future<void> clear();
}

class PlatformCloudCredentialStore implements CloudCredentialStore {
  PlatformCloudCredentialStore({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('intaroado/backup');

  final MethodChannel _channel;

  @override
  Future<String?> readPassword() async {
    try {
      return await _channel.invokeMethod<String>('getCloudPassword');
    } on Object catch (error) {
      debugPrint('Could not read cloud password: $error');
      return null;
    }
  }

  @override
  Future<void> writePassword(String password) async {
    await _channel.invokeMethod<void>('setCloudPassword', {
      'password': password,
    });
  }

  @override
  Future<void> clear() async {
    try {
      await _channel.invokeMethod<void>('clearCloudPassword');
    } on Object catch (error) {
      debugPrint('Could not clear cloud password: $error');
    }
  }
}

class CloudConfig {
  const CloudConfig({
    required this.serverUrl,
    required this.username,
    required this.appPassword,
    required this.remoteDir,
    this.autoUpload = false,
  });

  final String serverUrl;
  final String username;
  final String appPassword;
  final String remoteDir;
  final bool autoUpload;

  bool get isConfigured =>
      serverUrl.trim().isNotEmpty &&
      username.trim().isNotEmpty &&
      appPassword.isNotEmpty;

  String get authHeader =>
      'Basic ${base64Encode(utf8.encode('${username.trim()}:$appPassword'))}';

  Uri get directoryUri => _buildUri('');

  Uri fileUri(String name) => _buildUri(name);

  Uri _buildUri(String name) {
    final base = serverUrl.trim().endsWith('/')
        ? serverUrl.trim()
        : '${serverUrl.trim()}/';
    final segments = <String>[
      for (final part in remoteDir.split('/'))
        if (part.trim().isNotEmpty) part.trim(),
      if (name.isNotEmpty) name,
    ];
    final encoded = segments.map(Uri.encodeComponent).join('/');
    return Uri.parse('$base$encoded');
  }
}

/// 坚果云 WebDAV 同步与配置管理。
class CloudBackupService {
  CloudBackupService({
    WebDavClient? client,
    CloudCredentialStore? credentialStore,
    this.preferences,
  }) : _client = client ?? HttpWebDavClient(),
       _credentials = credentialStore ?? PlatformCloudCredentialStore();

  static const defaultServerUrl = 'https://dav.jianguoyun.com/dav/';
  static const defaultRemoteDir = 'inTaroAdo';

  static const serverUrlKey = 'cloud_server_url';
  static const usernameKey = 'cloud_username';
  static const remoteDirKey = 'cloud_remote_dir';
  static const autoUploadKey = 'cloud_auto_upload';

  final WebDavClient _client;
  final CloudCredentialStore _credentials;
  final SharedPreferences? preferences;

  static final RegExp _backupNamePattern = RegExp(
    r'^backup-\d{8}-\d{6}\.(?:json|itbak)$',
  );

  Future<SharedPreferences> _prefs() async =>
      preferences ?? await SharedPreferences.getInstance();

  Future<CloudConfig?> loadConfig() async {
    final prefs = await _prefs();
    final password = await _credentials.readPassword();
    final username = prefs.getString(usernameKey)?.trim() ?? '';
    final serverUrl = prefs.getString(serverUrlKey)?.trim() ?? defaultServerUrl;
    if (username.isEmpty || password == null || password.isEmpty) return null;
    return CloudConfig(
      serverUrl: serverUrl,
      username: username,
      appPassword: password,
      remoteDir: prefs.getString(remoteDirKey)?.trim() ?? defaultRemoteDir,
      autoUpload: prefs.getBool(autoUploadKey) ?? false,
    );
  }

  Future<void> saveConfig({
    required String serverUrl,
    required String username,
    required String appPassword,
    required String remoteDir,
    required bool autoUpload,
  }) async {
    final prefs = await _prefs();
    await _credentials.writePassword(appPassword);
    await prefs.setString(serverUrlKey, serverUrl.trim());
    await prefs.setString(usernameKey, username.trim());
    await prefs.setString(remoteDirKey, remoteDir.trim());
    await prefs.setBool(autoUploadKey, autoUpload);
  }

  Future<void> setAutoUpload(bool enabled) async {
    final prefs = await _prefs();
    await prefs.setBool(autoUploadKey, enabled);
  }

  Future<void> clearConfig() async {
    final prefs = await _prefs();
    await _credentials.clear();
    await prefs.remove(serverUrlKey);
    await prefs.remove(usernameKey);
    await prefs.remove(remoteDirKey);
    await prefs.remove(autoUploadKey);
  }

  Map<String, String> _headers(CloudConfig config) => {
    'Authorization': config.authHeader,
  };

  Future<void> _ensureDirectory(CloudConfig config) async {
    final response = await _client.request(
      'MKCOL',
      config.directoryUri,
      headers: _headers(config),
    );
    // 405 means the directory already exists.
    if (!response.isSuccess && response.statusCode != 405) {
      throw HttpException('mkcol_${response.statusCode}');
    }
  }

  /// 验证账号、应用密码与目录是否可用。
  Future<bool> testConnection(CloudConfig config) async {
    if (!config.isConfigured) return false;
    try {
      await _ensureDirectory(config);
      final response = await _client.request(
        'PROPFIND',
        config.directoryUri,
        headers: {..._headers(config), 'Depth': '0'},
      );
      return response.statusCode == 207 || response.isSuccess;
    } on Object catch (error) {
      debugPrint('Could not connect to WebDAV: $error');
      return false;
    }
  }

  Future<List<BackupRecord>> list(CloudConfig config) async {
    await _ensureDirectory(config);
    final response = await _client.request(
      'PROPFIND',
      config.directoryUri,
      headers: {..._headers(config), 'Depth': '1'},
    );
    if (response.statusCode != 207 && !response.isSuccess) {
      throw HttpException('propfind_${response.statusCode}');
    }
    final records = <BackupRecord>[];
    final hrefPattern = RegExp(r'<[a-zA-Z0-9_]*:?href>([^<]+)</');
    for (final match in hrefPattern.allMatches(response.text)) {
      final raw = match.group(1)?.replaceAll('&amp;', '&') ?? '';
      final decoded = Uri.decodeFull(raw);
      final name = decoded
          .split('/')
          .lastWhere((part) => part.isNotEmpty, orElse: () => '');
      if (_backupNamePattern.hasMatch(name)) {
        records.add(BackupRecord(name: name));
      }
    }
    records.sort((a, b) => b.name.compareTo(a.name));
    return records;
  }

  Future<BackupRecord> upload(
    CloudConfig config,
    String name,
    Uint8List bytes,
  ) async {
    if (!_backupNamePattern.hasMatch(name)) {
      throw const FormatException('invalid_backup_name');
    }
    // 手动同步也必须检查文件内容，防止仅改扩展名的明文备份被上传。
    if (!name.endsWith('.itbak') || !BackupCipher.isEncrypted(bytes)) {
      throw const FormatException('encrypted_backup_required');
    }
    await _ensureDirectory(config);
    final response = await _client.request(
      'PUT',
      config.fileUri(name),
      headers: {
        ..._headers(config),
        'Content-Type': 'application/octet-stream',
      },
      body: bytes,
    );
    if (!response.isSuccess) {
      throw HttpException('put_${response.statusCode}');
    }
    return BackupRecord(name: name, savedAt: DateTime.now());
  }

  Future<Uint8List> download(CloudConfig config, BackupRecord record) async {
    if (!_backupNamePattern.hasMatch(record.name)) {
      throw const FormatException('invalid_backup_name');
    }
    final response = await _client.request(
      'GET',
      config.fileUri(record.name),
      headers: _headers(config),
    );
    if (!response.isSuccess) {
      throw HttpException('get_${response.statusCode}');
    }
    return response.bytes;
  }

  Future<void> delete(CloudConfig config, BackupRecord record) async {
    if (!_backupNamePattern.hasMatch(record.name)) {
      throw const FormatException('invalid_backup_name');
    }
    final response = await _client.request(
      'DELETE',
      config.fileUri(record.name),
      headers: _headers(config),
    );
    // 404 表示云端已不存在该文件，按删除成功处理。
    if (!response.isSuccess && response.statusCode != 404) {
      throw HttpException('delete_${response.statusCode}');
    }
  }
}

class HttpException implements Exception {
  const HttpException(this.code);

  final String code;

  @override
  String toString() => code;
}

/// 本地公共目录 + 坚果云的混合存储：本地优先，云端兜底与可选自动上传。
class HybridBackupStorage implements BackupStorage {
  HybridBackupStorage({required this.local, this.cloud, this.cloudConfig});

  final BackupStorage local;
  final CloudBackupService? cloud;
  CloudConfig? cloudConfig;
  String? lastUploadError;

  bool get cloudEnabled =>
      cloud != null && cloudConfig != null && cloudConfig!.isConfigured;

  Future<void> refreshCloudConfig() async {
    if (cloud == null) return;
    cloudConfig = await cloud!.loadConfig();
  }

  Future<List<BackupRecord>> listRecords() async {
    final records = <BackupRecord>[...await local.list()];
    if (cloudEnabled) {
      try {
        records.addAll(await cloud!.list(cloudConfig!));
      } on Object catch (error) {
        debugPrint('Could not list cloud backups: $error');
      }
    }
    final unique = <String, BackupRecord>{};
    for (final record in records) {
      unique.putIfAbsent(record.name, () => record);
    }
    final sorted = unique.values.toList()
      ..sort((a, b) => b.name.compareTo(a.name));
    return sorted;
  }

  @override
  Future<List<BackupRecord>> list() => listRecords();

  @override
  Future<BackupRecord> write(String name, Uint8List bytes) async {
    final record = await local.write(name, bytes);
    lastUploadError = null;
    if (record.isEncrypted && cloudEnabled && cloudConfig!.autoUpload) {
      try {
        await cloud!.upload(cloudConfig!, name, bytes);
      } on Object catch (error) {
        lastUploadError = '$error';
        debugPrint('Could not upload backup to cloud: $error');
      }
    }
    return record;
  }

  @override
  Future<Uint8List> read(BackupRecord record) async {
    try {
      return await local.read(record);
    } on Object catch (localError) {
      if (!cloudEnabled) rethrow;
      try {
        return await cloud!.download(cloudConfig!, record);
      } on Object {
        throw localError;
      }
    }
  }

  @override
  Future<void> delete(BackupRecord record) async {
    Object? error;
    final localRecords = await local.list();
    if (localRecords.any((item) => item.name == record.name)) {
      try {
        await local.delete(record);
      } on Object catch (localError) {
        error = localError;
      }
    }
    if (cloudEnabled) {
      try {
        await cloud!.delete(cloudConfig!, record);
      } on Object catch (cloudError) {
        error ??= cloudError;
      }
    }
    if (error != null) throw error;
  }
}
