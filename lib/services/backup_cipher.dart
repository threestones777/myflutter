import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:sodium/sodium_sumo.dart';

class BackupPasswordRequired implements Exception {
  const BackupPasswordRequired();
}

class BackupAuthenticationException implements Exception {
  const BackupAuthenticationException();
}

class BackupTooLarge implements Exception {
  const BackupTooLarge();
}

/// ITBAK v1: magic + version | salt (16) | nonce (24) | ciphertext + tag.
/// 版本固定 KDF 参数，文件不能指定任意内存消耗。整个头部也参与认证。
abstract final class BackupCipher {
  static const _magic = [0x49, 0x54, 0x42, 0x41, 0x4b, 1];
  static const _saltEnd = 6 + 16;
  static const _headerLength = _saltEnd + 24;
  static const maxPlainBytes = 64 * 1024 * 1024;
  static const maxFileBytes = maxPlainBytes + 1024 * 1024;

  static bool isEncrypted(Uint8List bytes) {
    if (bytes.length <= _headerLength + 16 || bytes.length > maxFileBytes) {
      return false;
    }
    for (var i = 0; i < _magic.length; i++) {
      if (bytes[i] != _magic[i]) return false;
    }
    return true;
  }

  static SecureKey _derive(
    SodiumSumo sodium,
    String password,
    Uint8List header,
  ) {
    return sodium.crypto.pwhash.callStr(
      outLen: 32,
      password: password,
      salt: Uint8List.sublistView(header, _magic.length, _saltEnd),
      opsLimit: 2,
      memLimit: 64 * 1024 * 1024,
      alg: CryptoPwhashAlgorithm.argon2id13,
    );
  }

  static Future<Uint8List> encrypt(Uint8List plain, String password) =>
      Isolate.run(() async {
        if (password.trim().isEmpty || password.runes.length < 8) {
          throw const BackupPasswordRequired();
        }
        if (plain.length > maxPlainBytes) throw const BackupTooLarge();
        final sodium = await SodiumSumoInit.init();
        final header = sodium.randombytes.buf(_headerLength)..setAll(0, _magic);
        final compressed = Uint8List.fromList(gzip.encode(plain));
        final key = _derive(sodium, password, header);
        try {
          final cipher = sodium.crypto.aeadXChaCha20Poly1305IETF.encrypt(
            message: compressed,
            key: key,
            nonce: Uint8List.sublistView(header, _saltEnd),
            additionalData: header,
          );
          return (BytesBuilder(copy: false)
                ..add(header)
                ..add(cipher))
              .takeBytes();
        } finally {
          key.dispose();
        }
      });

  static Future<Uint8List> decrypt(Uint8List bytes, String password) =>
      Isolate.run(() async {
        if (!isEncrypted(bytes)) throw const FormatException('Invalid header');
        final sodium = await SodiumSumoInit.init();
        final header = Uint8List.sublistView(bytes, 0, _headerLength);
        final key = _derive(sodium, password, header);
        final Uint8List compressed;
        try {
          compressed = sodium.crypto.aeadXChaCha20Poly1305IETF.decrypt(
            cipherText: Uint8List.sublistView(bytes, _headerLength),
            key: key,
            nonce: Uint8List.sublistView(header, _saltEnd),
            additionalData: header,
          );
        } on SodiumException {
          throw const BackupAuthenticationException();
        } finally {
          key.dispose();
        }
        // 只解压认证成功的内容，并限制展开后的大小。
        final output = _BackupSink();
        gzip.decoder.startChunkedConversion(output)
          ..add(compressed)
          ..close();
        return output.buffer.takeBytes();
      });
}

class _BackupSink extends ByteConversionSink {
  final buffer = BytesBuilder();

  @override
  void add(List<int> chunk) {
    if (buffer.length + chunk.length > BackupCipher.maxPlainBytes) {
      throw const BackupTooLarge();
    }
    buffer.add(chunk);
  }

  @override
  void close() {}
}
