import 'dart:convert';
import 'dart:typed_data';

import 'package:enough_convert/gbk.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'book_format.dart';
import 'novel_file_store.dart';
import 'reading_cache.dart';
import 'reading_document.dart';
import 'system_fonts.dart';

/// 章节索引：只记录标题和正文区间，避免为整本书创建逐字对象。
class NovelChapter {
  const NovelChapter({
    required this.title,
    required this.contentStart,
    required this.end,
  });

  final String title;
  final int contentStart;
  final int end;
}

/// 解析结果：正文常驻内存（约几 MB），章节只做轻量索引。
class ParsedNovel {
  const ParsedNovel({
    required this.text,
    required this.chapters,
    this.document,
  });

  factory ParsedNovel.fromDocument(
    ReadingDocument document, {
    String Function(int)? pageLabel,
  }) {
    return ParsedNovel(
      text: '',
      document: document,
      chapters: [
        for (final (index, section) in document.sections.indexed)
          NovelChapter(
            title: pageLabel != null && section.title == (index + 1).toString()
                ? pageLabel(index + 1)
                : section.title,
            contentStart: 0,
            end: 0,
          ),
      ],
    );
  }

  final String text;
  final List<NovelChapter> chapters;
  final ReadingDocument? document;
}

/// 书架上的书籍信息。
class NovelBook {
  const NovelBook({
    required this.id,
    required this.path,
    required this.title,
    required this.author,
    this.cover,
  });

  /// 进度存储使用的唯一标识。
  final String id;

  /// 导入后保存在应用目录中的本地文件路径。
  final String path;
  final String title;
  final String author;
  final Uint8List? cover;
  BookFormat get format => BookFormat.fromPath(path) ?? BookFormat.txt;
}

/// 阅读进度：章节下标 + 章内句子/字下标，用于精确恢复到上一页。
class NovelProgress {
  const NovelProgress({
    required this.chapter,
    required this.sentenceIndex,
    required this.wordIndex,
    required this.total,
    required this.chapterTitle,
    required this.percent,
  });

  final int chapter;
  final int sentenceIndex;
  final int wordIndex;
  final int total;
  final String chapterTitle;

  /// 全书进度百分比（0-100）。
  final double percent;
}

/// 本地书籍导入、分格式加载与阅读进度存储。
class NovelService {
  NovelService._();

  static const double minFontSize = 14;
  static const double maxFontSize = 30;
  static const double defaultFontSize = 18;

  static const String _fontSizeKey = 'novel_reader_font_size';
  static const String _themeKey = 'novel_reader_theme';
  static const String _lineSpacingKey = 'novel_reader_line_spacing';
  static const String _firstLineIndentKey = 'novel_reader_first_line_indent';
  static const String _pageTurnKey = 'novel_reader_page_turn';
  static const String _fontFamilyKey = 'novel_reader_font_family';

  /// 章节标题：第X章/节/回/卷，以及常见的非编号章节。
  static final RegExp _chapterPattern = RegExp(
    r'^[ \t\u3000]*(第\s*[0-9０-９零〇○一二三四五六七八九十百千万两]+\s*[章节回卷][^\r\n]*'
    r'|序章[^\r\n]*|序言[^\r\n]*|楔子[^\r\n]*|引子[^\r\n]*|番外[^\r\n]*)',
    multiLine: true,
  );

  /// 逐本读取缩略图，避免同时打开大量 PDF。单个坏文件仍可在书架上删除。
  static Future<List<NovelBook>> listBooks() async {
    final books = <NovelBook>[];
    for (final path in await NovelFileStore.listFiles()) {
      try {
        books.add(await _describe(path));
      } on Object {
        books.add(_bookFromFile(path));
      }
    }
    return books;
  }

  static Future<NovelBook> _describe(String path) async {
    final format = BookFormat.fromPath(path)!;
    if (format == BookFormat.txt) return _bookFromFile(path);
    final info = await readBookInfo(path, format);
    return _bookFromFile(path, info);
  }

  static NovelBook _bookFromFile(String path, [ReadingDocument? info]) {
    final fileName = path.split(RegExp(r'[/\\]')).last;
    final baseName = fileName.substring(0, fileName.lastIndexOf('.')).trim();
    final quoted = RegExp(r'《([^《》]*)》').firstMatch(baseName);
    String title;
    String author;
    final format = BookFormat.fromPath(path);
    if (format != BookFormat.txt) {
      title = info?.title?.trim() ?? '';
      author = info?.author?.trim() ?? '';
      // 不把文档生成器写入的默认 creator 当成作者。
      if (format == BookFormat.docx && author.toLowerCase() == 'apache poi') {
        author = '';
      }
    } else if (quoted != null && quoted.group(1)!.trim().isNotEmpty) {
      // 书名号内的书名可能包含 '_'，优先整体提取，剩余部分作为作者。
      title = quoted.group(0)!.trim();
      author = baseName
          .replaceRange(quoted.start, quoted.end, '')
          .replaceFirst(RegExp(r'作者\s*[:：]?'), '')
          .replaceFirst(RegExp(r'^[_\-—\s]+|[_\-—\s]+$'), '')
          .trim();
    } else {
      final parts = baseName.split('_');
      title = parts.first.trim();
      author = parts.length > 1 ? parts.sublist(1).join('_').trim() : '';
    }
    return NovelBook(
      cover: info?.cover,
      id: 'file:$path',
      path: path,
      title: title.isEmpty ? baseName : title,
      author: author,
    );
  }

  static Future<NovelBook> importBook({
    required Uint8List bytes,
    required String fileName,
  }) => importStream(Stream.value(bytes), fileName);

  static Future<NovelBook> importStream(
    Stream<List<int>> data,
    String fileName,
  ) async {
    final path = await NovelFileStore.importStream(data, fileName);
    try {
      return await _describe(path);
    } on Object {
      // 只撤销本次创建的副本，不动用户选中的原件。
      await NovelFileStore.deleteFile(path);
      rethrow;
    }
  }

  /// 删除导入的书籍以及对应阅读进度；成功时返回 null。
  static Future<String?> deleteBook(NovelBook book) async {
    try {
      await NovelFileStore.deleteFile(book.path);
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_progressKey(book.id));
      if (book.format == BookFormat.pdf) {
        await prefs.remove('novel_pdf_reflow_${book.id}');
      }
      if (prefs.getString(_lastReadKey) == book.id) {
        await prefs.remove(_lastReadKey);
      }
      final replaced = prefs.getStringList(_replacedReadKey);
      if (replaced != null && replaced.contains(book.id)) {
        await prefs.setStringList(
          _replacedReadKey,
          replaced.where((id) => id != book.id).toList(),
        );
      }
      return null;
    } on Object catch (error) {
      return '$error';
    }
  }

  /// 读取并解析整本小说。解码和正则匹配都放到 isolate，避免首开卡顿。
  static Future<ParsedNovel> load(
    NovelBook book, {
    String Function(int)? pageLabel,
  }) async {
    if (book.format != BookFormat.txt) {
      return ParsedNovel.fromDocument(
        await loadReadingDocument(book.path, book.format),
        pageLabel: book.format == BookFormat.pdf ? pageLabel : null,
      );
    }
    final bytes = await NovelFileStore.readBytes(book.path);
    return compute(parseNovelBytes, bytes);
  }

  /// 纵向滚动与分页使用相同的块下标，图片和表格也能作为进度锚点。
  static List<ReadingBlock> chapterBlocks(ParsedNovel novel, int index) {
    if (novel.chapters.isEmpty) return const [];
    final safe = index.clamp(0, novel.chapters.length - 1);
    final blocks = novel.document?.sections[safe].blocks;
    if (blocks != null) return blocks;
    return [
      for (final line in chapterText(
        novel,
        safe,
      ).split('\n').map((line) => line.trim()))
        if (line.isNotEmpty) ReadingBlock(text: line),
    ];
  }

  /// 取某一章的正文文本（不含章节标题）。
  static String chapterText(ParsedNovel novel, int chapterIndex) {
    if (novel.chapters.isEmpty) {
      return '';
    }
    final safeIndex = chapterIndex.clamp(0, novel.chapters.length - 1).toInt();
    final chapter = novel.chapters[safeIndex];
    final blocks = novel.document?.sections[safeIndex].blocks;
    if (blocks != null) {
      return blocks
          .map(
            (block) =>
                block.table?.map((row) => row.join('\t')).join('\n') ??
                (block.image == null ? block.text : '\uFFFC'),
          )
          .join('\n');
    }
    final start = chapter.contentStart.clamp(0, novel.text.length).toInt();
    final end = chapter.end.clamp(start, novel.text.length).toInt();
    return novel.text.substring(start, end);
  }

  static String _progressKey(String bookId) => 'novel_progress_$bookId';

  static const String _lastReadKey = 'novel_last_read_book_id';
  static const String _replacedReadKey = 'novel_replaced_read_ids';

  /// 记录最近一次打开的书籍，供书架顶部主卡展示。
  /// 被替换下来的上一本当前阅读书记录在替换列表最前，回到书架时排在书架最前面。
  static Future<void> saveLastReadBookId(String bookId) async {
    final prefs = await SharedPreferences.getInstance();
    final previous = prefs.getString(_lastReadKey);
    final replaced = prefs.getStringList(_replacedReadKey) ?? const <String>[];
    final next = <String>[];
    if (previous != null && previous != bookId) {
      next.add(previous);
    }
    for (final id in replaced) {
      if (id != bookId && !next.contains(id)) {
        next.add(id);
      }
    }
    await prefs.setStringList(_replacedReadKey, next);
    await prefs.setString(_lastReadKey, bookId);
  }

  static Future<String?> loadLastReadBookId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_lastReadKey);
  }

  /// 被替换下来的阅读书 id，按最近替换的在前排列。
  static Future<List<String>> loadReplacedReadBookIds() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(_replacedReadKey) ?? const <String>[];
  }

  static Future<NovelProgress?> loadProgress(String bookId) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_progressKey(bookId));
    if (raw == null) {
      return null;
    }
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final chapter = (map['chapter'] as num?)?.toInt() ?? 0;
      final total = (map['total'] as num?)?.toInt() ?? 0;
      final percent =
          (map['percent'] as num?)?.toDouble() ??
          ((chapter + ((map['fraction'] as num?)?.toDouble() ?? 0)) /
                  (total <= 0 ? 1 : total) *
                  100)
              .clamp(0, 100)
              .toDouble();
      return NovelProgress(
        chapter: chapter,
        sentenceIndex: (map['sentenceIndex'] as num?)?.toInt() ?? 0,
        wordIndex: (map['wordIndex'] as num?)?.toInt() ?? 0,
        total: total,
        chapterTitle: map['chapterTitle'] as String? ?? '',
        percent: percent,
      );
    } on Object {
      return null;
    }
  }

  static Future<void> saveProgress(
    String bookId, {
    required int chapter,
    required int sentenceIndex,
    required int wordIndex,
    required int total,
    required String chapterTitle,
    required double percent,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _progressKey(bookId),
      jsonEncode({
        'chapter': chapter,
        'sentenceIndex': sentenceIndex,
        'wordIndex': wordIndex,
        'total': total,
        'chapterTitle': chapterTitle,
        'percent': percent,
      }),
    );
  }

  static Future<double> loadFontSize() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getDouble(_fontSizeKey) ?? defaultFontSize;
  }

  static Future<void> saveFontSize(double size) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_fontSizeKey, size);
  }

  static Future<int> loadThemeIndex() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_themeKey) ?? 0;
  }

  static Future<void> saveThemeIndex(int index) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_themeKey, index);
  }

  /// 行距档位：0 紧凑、1 标准、2 宽松。
  static Future<int> loadLineSpacingIndex() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_lineSpacingKey) ?? 1;
  }

  static Future<void> saveLineSpacingIndex(int index) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_lineSpacingKey, index);
  }

  /// 段落首行是否缩进两字；未保存过时默认缩进。
  static Future<bool> loadFirstLineIndent() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_firstLineIndentKey) ?? true;
  }

  static Future<void> saveFirstLineIndent(bool indent) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_firstLineIndentKey, indent);
  }

  /// 翻页方式：0 左右滑动、1 上下滑动、2 仿真翻页。
  static Future<int> loadPageTurnMode() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_pageTurnKey) ?? 0;
  }

  static Future<void> savePageTurnMode(int mode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_pageTurnKey, mode);
  }

  static Future<String> loadFontFamily() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_fontFamilyKey) ?? SystemFontsService.defaultFontId;
  }

  static Future<void> saveFontFamily(String id) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_fontFamilyKey, id);
  }
}

/// 在 isolate 中执行：解码字节 + 正则提取章节。
ParsedNovel parseNovelBytes(Uint8List bytes) {
  final text = _decodeNovelBytes(bytes);
  return ParsedNovel(text: text, chapters: _splitChapters(text));
}

String _decodeNovelBytes(Uint8List bytes) {
  if (bytes.isEmpty) {
    return '';
  }
  // UTF-8 BOM
  if (bytes.length >= 3 &&
      bytes[0] == 0xEF &&
      bytes[1] == 0xBB &&
      bytes[2] == 0xBF) {
    return utf8.decode(bytes.sublist(3), allowMalformed: true);
  }
  // UTF-16 BOM
  if (bytes.length >= 2 && bytes[0] == 0xFF && bytes[1] == 0xFE) {
    return _decodeUtf16(bytes, 2, Endian.little);
  }
  if (bytes.length >= 2 && bytes[0] == 0xFE && bytes[1] == 0xFF) {
    return _decodeUtf16(bytes, 2, Endian.big);
  }
  try {
    return utf8.decode(bytes);
  } on FormatException {
    // 兼容 GBK/GB18030 编码的旧 txt，无法识别时再用替换字符兜底。
    try {
      return const GbkCodec(allowInvalid: true).decode(bytes);
    } on Object {
      return utf8.decode(bytes, allowMalformed: true);
    }
  }
}

String _decodeUtf16(Uint8List bytes, int offset, Endian endian) {
  final length = (bytes.length - offset) ~/ 2;
  if (length <= 0) {
    return '';
  }
  final data = ByteData.sublistView(bytes);
  final codeUnits = Uint16List(length);
  for (var i = 0; i < length; i++) {
    codeUnits[i] = data.getUint16(offset + i * 2, endian);
  }
  return String.fromCharCodes(codeUnits);
}

List<NovelChapter> _splitChapters(String text) {
  final matches = NovelService._chapterPattern.allMatches(text).toList();
  if (matches.isEmpty) {
    return _chunkChapters(text);
  }
  final chapters = <NovelChapter>[];
  final firstStart = matches.first.start;
  if (firstStart > 0 && text.substring(0, firstStart).trim().isNotEmpty) {
    chapters.add(NovelChapter(title: '前言', contentStart: 0, end: firstStart));
  }

  // 有些 txt 会先输出一行干净的“第X章 标题”，紧接着一行把标题和首句拼在一起，
  // 这两行要合并成一章，否则会出现空章节，重新进入时停留在“本章暂无内容”。
  String? pendingTitle;
  for (var i = 0; i < matches.length; i++) {
    final match = matches[i];
    final end = i + 1 < matches.length ? matches[i + 1].start : text.length;
    final rawTitle = match.group(0)!;
    final title = rawTitle.trim();

    if (text.substring(match.end, end).trim().isEmpty) {
      pendingTitle = title;
      continue;
    }

    var chapterTitle = title;
    var contentStart = match.end;
    if (pendingTitle != null && title.startsWith(pendingTitle)) {
      chapterTitle = pendingTitle;
      final titleOffset = rawTitle.indexOf(pendingTitle);
      if (titleOffset >= 0) {
        contentStart = match.start + titleOffset + pendingTitle.length;
        while (contentStart < end) {
          final unit = text.codeUnitAt(contentStart);
          if (unit == 0x20 || unit == 0x09 || unit == 0x3000) {
            contentStart++;
          } else {
            break;
          }
        }
      }
    }
    pendingTitle = null;
    chapters.add(
      NovelChapter(title: chapterTitle, contentStart: contentStart, end: end),
    );
  }
  return chapters;
}

/// 没有识别到章节标题时，按字符数切块，避免整本书一次性渲染。
List<NovelChapter> _chunkChapters(String text) {
  const chunkSize = 3000;
  final chapters = <NovelChapter>[];
  var start = 0;
  var index = 1;
  while (start < text.length) {
    var end = (start + chunkSize).clamp(0, text.length).toInt();
    if (end < text.length) {
      final newline = text.indexOf('\n', end);
      if (newline != -1 && newline - end < 500) {
        end = newline;
      }
    }
    chapters.add(
      NovelChapter(title: '第$index节', contentStart: start, end: end),
    );
    start = end;
    index++;
  }
  return chapters;
}
