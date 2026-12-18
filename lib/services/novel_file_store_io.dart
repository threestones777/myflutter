import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// 导入的 txt 统一复制到应用文档目录下的 novels 文件夹，保证重启后仍可读取。
class NovelFileStore {
  NovelFileStore._();

  static Future<Directory> _novelDirectory() async {
    final base = await getApplicationDocumentsDirectory();
    final directory = Directory(p.join(base.path, 'novels'));
    if (!await directory.exists()) {
      await directory.create(recursive: true);
    }
    return directory;
  }

  static Future<List<String>> listFiles() async {
    final directory = await _novelDirectory();
    final files = <File>[];
    await for (final entity in directory.list()) {
      if (entity is File && _isSupported(entity.path)) {
        files.add(entity);
      }
    }
    final items = <({File file, DateTime modified})>[];
    for (final file in files) {
      try {
        items.add((file: file, modified: (await file.stat()).modified));
      } on FileSystemException {
        // 忽略读取失败的单个文件。
      }
    }
    // 旧导入的在前，新添加的排在后面。
    items.sort((a, b) => a.modified.compareTo(b.modified));
    return items.map((item) => item.file.path).toList(growable: false);
  }

  static Future<String> importBytes(Uint8List bytes, String fileName) async {
    final directory = await _novelDirectory();
    var name = p.basename(fileName).trim();
    if (name.isEmpty) {
      name = 'imported.txt';
    }
    if (!_isSupported(name)) {
      name = '$name.txt';
    }
    final destination = File(p.join(directory.path, name));
    await destination.writeAsBytes(bytes, flush: true);
    return destination.path;
  }

  static bool _isSupported(String path) {
    return path.toLowerCase().endsWith('.txt');
  }

  static Future<Uint8List> readBytes(String path) {
    return File(path).readAsBytes();
  }

  static Future<void> deleteFile(String path) async {
    final file = File(path);
    if (await file.exists()) {
      await file.delete();
    }
  }
}
