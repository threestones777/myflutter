import 'dart:convert';
import 'dart:typed_data';

import 'package:sodium/sodium_sumo.dart';

class NoteAuthenticationException implements Exception {
  const NoteAuthenticationException();
}

/// 单条便签的一次编辑会话。ITN v1 的二进制布局为
/// 标识和版本 | 盐 (16) | 随机数 (24) | 密文 | 认证标签 (16)，整体用 Base64 保存。
/// 便签 ID 与头部共同参与认证。每次自动保存更新随机数，关闭时释放密钥。
final class NoteCipher {
  NoteCipher._(this._sodium, this._id, this._salt, this._key);

  static const _magic = [0x49, 0x54, 0x4e, 1];
  static const _saltEnd = 4 + 16;
  static const _headerLength = _saltEnd + 24;

  final SodiumSumo _sodium;
  final Uint8List _id;
  final Uint8List _salt;
  SecureKey? _key;

  static bool _accepts(String password) =>
      password.trim().isNotEmpty && password.runes.length >= 8;

  static Future<NoteCipher> create(String noteId, String password) async {
    if (!_accepts(password)) {
      throw ArgumentError('Invalid note password');
    }
    final sodium = await SodiumSumoInit.init();
    return _derive(sodium, noteId, password, sodium.randombytes.buf(16));
  }

  static Future<NoteCipher> open(
    String noteId,
    String password,
    String payload,
  ) async {
    final bytes = _decode(payload);
    if (!_accepts(password)) throw const NoteAuthenticationException();
    final sodium = await SodiumSumoInit.init();
    final cipher = await _derive(
      sodium,
      noteId,
      password,
      bytes.sublist(_magic.length, _saltEnd),
    );
    try {
      // 返回会话前必须验证密码，不能让错误的密钥覆盖原始内容。
      final plain = cipher._decryptBytes(bytes);
      plain.fillRange(0, plain.length, 0);
      return cipher;
    } catch (_) {
      cipher.dispose();
      rethrow;
    }
  }

  static Future<NoteCipher> _derive(
    SodiumSumo sodium,
    String noteId,
    String password,
    Uint8List salt,
  ) async {
    final key = await sodium.runIsolated<SecureKey>(
      (_, _) => sodium.crypto.pwhash.callStr(
        outLen: 32,
        password: password,
        salt: salt,
        opsLimit: 2,
        memLimit: 64 * 1024 * 1024,
        alg: CryptoPwhashAlgorithm.argon2id13,
      ),
    );
    return NoteCipher._(sodium, utf8.encode(noteId), salt, key);
  }

  /// 读取列表和导入备份时只检查格式，内容认证由 [open] 完成。
  static bool isValid(String payload) {
    try {
      _decode(payload);
      return true;
    } on FormatException {
      return false;
    }
  }

  static Uint8List _decode(String payload) {
    final bytes = base64Decode(payload);
    if (bytes.length < _headerLength + 16 || base64Encode(bytes) != payload) {
      throw const FormatException('Invalid encrypted note');
    }
    for (var i = 0; i < _magic.length; i++) {
      if (bytes[i] != _magic[i]) {
        throw const FormatException('Unknown note format');
      }
    }
    return bytes;
  }

  SecureKey get _sessionKey => _key ?? (throw StateError('Note is locked'));

  String encrypt(String plaintext) {
    final key = _sessionKey;
    final header = _sodium.randombytes.buf(_headerLength)
      ..setAll(0, _magic)
      ..setAll(_magic.length, _salt);
    final plain = utf8.encode(plaintext);
    try {
      final cipher = _sodium.crypto.aeadXChaCha20Poly1305IETF.encrypt(
        message: plain,
        nonce: Uint8List.sublistView(header, _saltEnd),
        key: key,
        additionalData: Uint8List.fromList([...header, ..._id]),
      );
      return base64Encode(
        (BytesBuilder(copy: false)
              ..add(header)
              ..add(cipher))
            .takeBytes(),
      );
    } finally {
      plain.fillRange(0, plain.length, 0);
    }
  }

  String decrypt(String payload) {
    final plain = _decryptBytes(_decode(payload));
    try {
      return utf8.decode(plain);
    } finally {
      plain.fillRange(0, plain.length, 0);
    }
  }

  Uint8List _decryptBytes(Uint8List bytes) {
    final header = Uint8List.sublistView(bytes, 0, _headerLength);
    try {
      return _sodium.crypto.aeadXChaCha20Poly1305IETF.decrypt(
        cipherText: Uint8List.sublistView(bytes, _headerLength),
        nonce: Uint8List.sublistView(header, _saltEnd),
        key: _sessionKey,
        additionalData: Uint8List.fromList([...header, ..._id]),
      );
    } on SodiumException {
      throw const NoteAuthenticationException();
    }
  }

  void dispose() {
    _key?.dispose();
    _key = null;
  }
}
