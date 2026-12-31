import 'dart:typed_data';

/// 不支持本地文件系统的平台（如 Web）使用空实现。
class NovelFileStore {
  NovelFileStore._();

  static Future<List<String>> listFiles() async => const <String>[];

  static Future<String> importStream(
    Stream<List<int>> data,
    String fileName,
  ) async {
    throw UnsupportedError('当前平台不支持导入本地文件');
  }

  static Future<Uint8List?> readCache(String path, String key) async => null;

  static Future<void> writeCache(
    String path,
    String key,
    Uint8List bytes,
  ) async {}

  static Future<Uint8List> readBytes(String path) async {
    throw UnsupportedError('当前平台不支持读取本地文件');
  }

  static Future<void> deleteFile(String path) async {
    throw UnsupportedError('当前平台不支持删除本地文件');
  }
}
