import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'book_format.dart';

/// 导入的书籍统一复制到应用文档目录下的 novels 文件夹，保证重启后仍可读取。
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
      if (entity is File && BookFormat.fromPath(entity.path) != null) {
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

  /// 先写入临时文件，读完并校验成功后再加入书架。保留同名旧书及其进度。
  static Future<String> importStream(
    Stream<List<int>> data,
    String fileName,
  ) async {
    final name = p.basename(fileName).trim();
    final format = BookFormat.fromPath(name);
    if (format == null) throw const FormatException('Unsupported book format');
    final directory = await _novelDirectory();
    final temp = await directory.createTemp('.import-');
    final file = File(p.join(temp.path, 'book'));
    try {
      final sink = file.openWrite();
      try {
        await sink.addStream(data);
      } finally {
        await sink.close();
      }
      final header = await file.open();
      try {
        final magic = String.fromCharCodes(await header.read(1024));
        if (magic.isEmpty ||
            (format == BookFormat.pdf && !magic.contains('%PDF-')) ||
            ((format == BookFormat.epub || format == BookFormat.docx) &&
                !magic.startsWith('PK'))) {
          throw const FormatException('Invalid book file');
        }
      } finally {
        await header.close();
      }
      var destination = File(p.join(directory.path, name));
      for (var i = 2; await destination.exists(); i++) {
        final suffix = ' ($i)${p.extension(name)}';
        destination = File(
          p.join(directory.path, p.basenameWithoutExtension(name) + suffix),
        );
      }
      return (await file.rename(destination.path)).path;
    } finally {
      await temp.delete(recursive: true);
    }
  }

  // 每本书独立缓存，系统清理缓存后仍可从原件重建。
  static Future<Directory> _cacheDirectory(String path) async {
    final cache = await getApplicationCacheDirectory();
    return Directory(p.join(cache.path, 'reader-v1', p.basename(path)));
  }

  static Future<File> _cacheFile(String path, String key) async {
    final dir = await _cacheDirectory(path);
    final stat = await File(path).stat();
    return File(
      p.join(
        dir.path,
        '$key-${stat.size}-${stat.modified.microsecondsSinceEpoch}',
      ),
    );
  }

  static Future<Uint8List?> readCache(String path, String key) async {
    try {
      final file = await _cacheFile(path, key);
      if (await file.exists()) return await file.readAsBytes();
    } on Exception {
      // 缓存不可用时，正常加载源文件。
    }
    return null;
  }

  static Future<void> writeCache(
    String path,
    String key,
    Uint8List bytes,
  ) async {
    try {
      final file = await _cacheFile(path, key);
      await file.parent.create(recursive: true);
      await file.writeAsBytes(bytes);
    } on Exception {
      // 缓存写入失败不能阻止阅读。
    }
  }

  static Future<Uint8List> readBytes(String path) {
    return File(path).readAsBytes();
  }

  static Future<void> deleteFile(String path) async {
    final file = File(path);
    if (await file.exists()) {
      await file.delete();
    }
    try {
      final cache = await _cacheDirectory(path);
      if (await cache.exists()) await cache.delete(recursive: true);
    } on Exception {
      // 书籍已删除，残留缓存可由系统回收。
    }
  }
}
