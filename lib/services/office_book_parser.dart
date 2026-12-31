import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html;
import 'package:path/path.dart' as p;
import 'package:xml/xml.dart';

import 'reading_document.dart';

/// EPUB 与 DOCX 都是 ZIP 容器。仅读取书内引用的条目，不解压到磁盘，
/// 不加载外部资源。限制累计读取量，避免重复引用的资源占用过多内存。
class _Package {
  _Package(Uint8List bytes)
    : archive = ZipDecoder().decodeBytes(bytes, verify: true) {
    if (archive.length > 20000) throw const FormatException('文档包含的文件过多');
  }

  final Archive archive;
  int _remaining = 128 * 1024 * 1024;

  Uint8List? read(String? path) {
    if (path == null || path.isEmpty) return null;
    final file = archive.find(path);
    if (file == null || !file.isFile || file.isSymbolicLink) return null;
    if (file.size > 32 * 1024 * 1024 || file.size > _remaining) {
      throw const FormatException('文档解压后内容过大');
    }
    _remaining -= file.size;
    return file.content;
  }

  String text(String? path) {
    final data = read(path);
    if (data == null) throw const FormatException('文档缺少必要的内容');
    return utf8.decode(data);
  }

  XmlElement xml(String? path) => XmlDocument.parse(text(path)).rootElement;

  XmlElement? optionalXml(String? path) {
    if (path == null || archive.find(path) == null) return null;
    return xml(path);
  }
}

extension on XmlElement {
  String? attr(String name) => getAttribute(name, namespaceUri: '*');
  Iterable<XmlElement> all(String name) =>
      findAllElements(name, namespaceUri: '*');
  Iterable<XmlElement> direct(String name) =>
      findElements(name, namespaceUri: '*');
  XmlElement? child(String name) => direct(name).firstOrNull;
  String? childText(String name) => _clean(child(name)?.innerText);
}

String? _clean(String? text) {
  final value = text?.replaceAll(RegExp(r'\s+'), ' ').trim();
  return value == null || value.isEmpty ? null : value;
}

String? _localPath(String source, String? href) {
  if (href == null || href.isEmpty) return null;
  final uri = Uri.tryParse(href);
  if (uri == null || uri.hasScheme || uri.hasAuthority) return null;
  final path = Uri.decodeComponent(uri.path).replaceAll(r'\', '/');
  if (path.isEmpty) return source;
  final result = p.posix.normalize(
    path.startsWith('/')
        ? path.substring(1)
        : p.posix.join(p.posix.dirname(source), path),
  );
  if (result.startsWith('../') || result.startsWith('/')) return null;
  return result;
}

/// 同一段的多个行内元素合成一个正文块。换行、插图、表格会结束当前段落。
class _Paragraphs {
  final blocks = <ReadingBlock>[];
  final _text = StringBuffer();
  bool _bold = true;
  bool _italic = true;

  void append(String value, {bool bold = false, bool italic = false}) {
    _text.write(value);
    if (value.trim().isNotEmpty) {
      _bold &= bold;
      _italic &= italic;
    }
  }

  void end() {
    final text = _clean(_text.toString());
    if (text != null) {
      blocks.add(ReadingBlock(text: text, bold: _bold, italic: _italic));
    }
    _text.clear();
    _bold = _italic = true;
  }

  void image(Uint8List? bytes) {
    if (bytes == null || bytes.isEmpty) return;
    end();
    blocks.add(ReadingBlock(image: bytes));
  }

  void table(List<List<String>> rows) {
    end();
    if (rows.isNotEmpty && rows.any((row) => row.isNotEmpty)) {
      blocks.add(ReadingBlock(table: rows));
    }
  }
}

ReadingDocument parseEpub(Uint8List bytes) {
  final book = _Package(bytes);
  final container = book.xml('META-INF/container.xml');
  final opfPath = _localPath(
    '',
    container.all('rootfile').firstOrNull?.attr('full-path'),
  );
  if (opfPath == null) throw const FormatException('EPUB 缺少书籍信息');
  final opf = book.xml(opfPath);
  final metadata = opf.child('metadata');
  final spine = opf.child('spine');
  if (spine == null) throw const FormatException('EPUB 缺少阅读顺序');
  final paths = <String, String>{};
  String? navPath;
  String? ncxPath;
  String? coverPath;
  for (final item in opf.all('item')) {
    final id = item.attr('id');
    final path = _localPath(opfPath, item.attr('href'));
    if (path == null || id == null) continue;
    paths[id] = path;
    final properties =
        item.attr('properties')?.split(RegExp(r'\s+')) ?? const [];
    if (properties.contains('nav')) navPath = path;
    if (properties.contains('cover-image')) coverPath = path;
    if (item.attr('media-type') == 'application/x-dtbncx+xml') ncxPath = path;
  }
  final coverId = metadata
      ?.direct('meta')
      .where((e) => e.attr('name') == 'cover')
      .firstOrNull
      ?.attr('content');
  coverPath ??= paths[coverId];
  final toc = _epubToc(book, navPath, paths[spine.attr('toc')] ?? ncxPath);
  final sections = <ReadingSection>[];
  Uint8List? cover = book.read(coverPath);
  for (final ref in spine.direct('itemref')) {
    final path = paths[ref.attr('idref')];
    if (path == null || path == navPath || ref.attr('linear') == 'no') continue;
    final chapter = _HtmlChapter(book, path, toc[path] ?? const {});
    chapter.parse();
    // 常见的封面页仅含一张图，已由书架展示。
    if (sections.isEmpty &&
        !toc.containsKey(path) &&
        ((coverPath != null && chapter.firstImage == coverPath) ||
            const {
              'cover',
              'titlepage',
            }.contains(p.posix.basenameWithoutExtension(path).toLowerCase())) &&
        chapter.sections.length == 1 &&
        chapter.sections.first.blocks.length == 1 &&
        chapter.sections.first.blocks.first.image != null) {
      cover ??= chapter.sections.first.blocks.first.image;
      continue;
    }
    sections.addAll(chapter.sections);
  }
  if (sections.isEmpty) throw const FormatException('EPUB 没有可阅读的章节');
  return ReadingDocument(
    sections: sections,
    title: metadata?.childText('title'),
    author: metadata?.childText('creator'),
    cover: cover,
  );
}

/// 目录只提供标题和锚点，章节的实际顺序由 OPF spine 决定。
Map<String, Map<String, String>> _epubToc(
  _Package book,
  String? nav,
  String? ncx,
) {
  final toc = <String, Map<String, String>>{};
  void add(String source, String? href, String? label) {
    final path = _localPath(source, href);
    final title = _clean(label);
    if (path == null || title == null) return;
    final anchor = Uri.decodeComponent(Uri.parse(href!).fragment);
    (toc[path] ??= {})[anchor] = title;
  }

  if (nav != null && book.archive.find(nav) != null) {
    final menus = html.parse(book.text(nav)).querySelectorAll('nav');
    final menu =
        menus
            .where(
              (m) =>
                  m.attributes['epub:type'] == 'toc' ||
                  m.attributes['role'] == 'doc-toc',
            )
            .firstOrNull ??
        menus.firstOrNull;
    if (menu != null) {
      for (final link in menu.querySelectorAll('a[href]')) {
        add(nav, link.attributes['href'], link.text);
      }
    }
  }
  if (toc.isEmpty && ncx != null) {
    final map = book.optionalXml(ncx);
    if (map != null) {
      for (final point in map.all('navPoint')) {
        add(
          ncx,
          point.child('content')?.attr('src'),
          point.child('navLabel')?.innerText,
        );
      }
    }
  }
  return toc;
}

class _HtmlChapter {
  _HtmlChapter(this.book, this.path, this.titles);

  final _Package book;
  final String path;
  final Map<String, String> titles;
  final sections = <ReadingSection>[];
  var _paragraphs = _Paragraphs();
  String? _title;
  String? firstImage;

  void parse() {
    final document = html.parse(book.text(path));
    _title = titles[''];
    final body = document.body;
    if (body != null) _visit(body, 0);
    _finish();
  }

  void _finish() {
    _paragraphs.end();
    final blocks = _paragraphs.blocks;
    if (blocks.isEmpty) return;
    final title =
        _title ??
        titles.values.firstOrNull ??
        p.posix.basenameWithoutExtension(path);
    if (blocks.length > 1 && blocks.first.text == title) blocks.removeAt(0);
    sections.add(ReadingSection(title: title, blocks: blocks));
    _paragraphs = _Paragraphs();
  }

  void _visit(
    dom.Node node,
    int depth, {
    bool bold = false,
    bool italic = false,
  }) {
    if (depth > 128) throw const FormatException('EPUB 章节嵌套过深');
    if (node is dom.Text) {
      _paragraphs.append(node.data, bold: bold, italic: italic);
      return;
    }
    if (node is! dom.Element) return;
    final tag = node.localName;
    if (const {
          'style',
          'script',
          'noscript',
          'nav',
          'template',
          'rt',
          'rp',
        }.contains(tag) ||
        node.attributes.containsKey('hidden')) {
      return;
    }

    final label =
        titles[node.id.isNotEmpty ? node.id : node.attributes['name']];
    if (label != null) {
      _finish();
      _title = label;
    }
    if (tag == 'img' || tag == 'image') {
      final src =
          node.attributes['src'] ??
          node.attributes['href'] ??
          node.attributes.entries
              .where((e) => e.key.toString() == 'xlink:href')
              .firstOrNull
              ?.value;
      final imagePath = _localPath(path, src);
      firstImage ??= imagePath;
      _paragraphs.image(book.read(imagePath));
      return;
    }
    if (tag == 'table') {
      _paragraphs.table([
        for (final row in node.querySelectorAll('tr'))
          [
            for (final c in row.children.where(
              (e) => e.localName == 'td' || e.localName == 'th',
            ))
              _clean(c.text) ?? '',
          ],
      ]);
      for (final image in node.querySelectorAll('img,image')) {
        _visit(image, depth + 1);
      }
      return;
    }
    final heading = const {'h1', 'h2', 'h3', 'h4', 'h5', 'h6'}.contains(tag);
    final separate =
        heading ||
        const {
          'p',
          'br',
          'div',
          'li',
          'section',
          'article',
          'blockquote',
          'figure',
          'figcaption',
          'pre',
          'hr',
          'dt',
          'dd',
        }.contains(tag);
    if (separate) _paragraphs.end();
    if (heading && _paragraphs.blocks.isEmpty) _title ??= _clean(node.text);
    for (final child in node.nodes) {
      _visit(
        child,
        depth + 1,
        bold: bold || heading || tag == 'b' || tag == 'strong',
        italic: italic || tag == 'i' || tag == 'em',
      );
    }
    if (separate) _paragraphs.end();
  }
}

ReadingDocument parseDocx(Uint8List bytes) {
  final book = _Package(bytes);
  const main = 'word/document.xml';
  final body = book.xml(main).child('body');
  if (body == null) throw const FormatException('DOCX 缺少正文');
  final meta = book.optionalXml('docProps/core.xml');
  final links = book.optionalXml('word/_rels/document.xml.rels');
  final media = <String, String?>{
    if (links != null)
      for (final rel in links.direct('Relationship'))
        if (rel.attr('TargetMode') != 'External' && rel.attr('Id') != null)
          rel.attr('Id')!: _localPath(main, rel.attr('Target')),
  };
  final headings = <String>{};
  final styles = book.optionalXml('word/styles.xml');
  if (styles != null) {
    for (final style in styles.direct('style')) {
      final id = style.attr('styleId');
      if (id != null &&
          (_isHeading(style.child('name')?.attr('val')) ||
              _hasOutline(style.child('pPr')))) {
        headings.add(id);
      }
    }
  }
  final paragraphs = _Paragraphs();
  final titles = <int>{};
  for (final node in _bodyElements(body)) {
    if (node.localName == 'tbl') {
      paragraphs.table([
        for (final row in node.direct('tr'))
          [for (final cell in row.direct('tc')) _cellText(cell)],
      ]);
      // 表内图片单独放在该表后，仍可放大查看。
      for (final image in node.descendantElements.where(_isWordImage)) {
        paragraphs.image(_wordImage(book, media, image));
      }
      continue;
    }
    final props = node.child('pPr');
    final style = props?.child('pStyle')?.attr('val');
    final heading =
        _isHeading(style) || headings.contains(style) || _hasOutline(props);
    final start = paragraphs.blocks.length;
    for (final run in node.all('r')) {
      final format = run.child('rPr');
      final bold = _enabled(format?.child('b'));
      final italic = _enabled(format?.child('i'));
      for (final item in run.descendantElements) {
        switch (item.localName) {
          case 't':
            paragraphs.append(item.innerText, bold: bold, italic: italic);
          case 'br':
          case 'cr':
            paragraphs.end();
          case 'tab':
            paragraphs.append(' ');
          case 'blip':
          case 'imagedata':
            paragraphs.image(_wordImage(book, media, item));
        }
      }
    }
    paragraphs.end();
    if (heading &&
        start < paragraphs.blocks.length &&
        paragraphs.blocks[start].text.isNotEmpty) {
      titles.add(start);
    }
  }
  final blocks = paragraphs.blocks;
  if (blocks.isEmpty) throw const FormatException('DOCX 没有可阅读的内容');
  // 部分导出工具只给标题加粗，不保留 Word 大纲或标题样式。
  if (titles.isEmpty) {
    for (final (i, block) in blocks.indexed) {
      if (block.bold && block.text.length <= 48 && block.text.isNotEmpty) {
        titles.add(i);
      }
    }
  }
  final sections = <ReadingSection>[];
  var start = 0;
  var title = meta?.childText('title') ?? '正文';
  var characters = 0;
  for (final (i, block) in blocks.indexed) {
    final heading =
        titles.contains(i) && i + 1 < blocks.length && !titles.contains(i + 1);
    if (!heading && (titles.isNotEmpty || characters < 5000)) {
      characters += block.text.length;
      continue;
    }
    if (i > start) {
      sections.add(
        ReadingSection(title: title, blocks: blocks.sublist(start, i)),
      );
    }
    title = heading ? block.text : '第${sections.length + 1}节';
    start = heading ? i + 1 : i;
    characters = 0;
  }
  sections.add(ReadingSection(title: title, blocks: blocks.sublist(start)));
  return ReadingDocument(
    sections: sections,
    title: meta?.childText('title'),
    author: meta?.childText('creator'),
  );
}

Iterable<XmlElement> _bodyElements(XmlElement node) sync* {
  for (final child in node.childElements) {
    switch (child.localName) {
      case 'p':
      case 'tbl':
        yield child;
      case 'sdt':
      case 'sdtContent':
      case 'customXml':
      case 'ins':
        yield* _bodyElements(child);
    }
  }
}

bool _enabled(XmlElement? element) =>
    element != null &&
    !const {'0', 'false', 'off'}.contains(element.attr('val'));

bool _hasOutline(XmlElement? props) {
  final level = int.tryParse(props?.child('outlineLvl')?.attr('val') ?? '');
  return level != null && level >= 0 && level < 9;
}

bool _isHeading(String? style) =>
    style != null &&
    RegExp(r'^(heading|标题)\s*[1-9]$', caseSensitive: false).hasMatch(style);

bool _isWordImage(XmlElement node) =>
    node.localName == 'blip' || node.localName == 'imagedata';

Uint8List? _wordImage(
  _Package book,
  Map<String, String?> media,
  XmlElement node,
) => book.read(media[node.attr('embed') ?? node.attr('id')]);

String _cellText(XmlElement cell) {
  final text = StringBuffer();
  for (final element in cell.descendantElements) {
    switch (element.localName) {
      case 't':
        text.write(element.innerText);
      case 'p':
      case 'tab':
      case 'br':
        text.write(' ');
    }
  }
  return _clean(text.toString()) ?? '';
}
