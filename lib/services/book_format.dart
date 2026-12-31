import 'package:path/path.dart' as p;

/// 导入选择器、文件存储与阅读路由共用的格式清单。
enum BookFormat {
  txt,
  epub,
  pdf,
  docx;

  static final extensions = values
      .map((format) => format.name)
      .toList(growable: false);

  static BookFormat? fromPath(String path) {
    final extension = p.extension(path).toLowerCase();
    return values.where((format) => '.${format.name}' == extension).firstOrNull;
  }
}
