import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intaroado/pages/novel_reader.dart';
import 'package:intaroado/services/book_format.dart';
import 'package:intaroado/services/novel_file_store.dart';
import 'package:intaroado/services/novel_service.dart';
import 'package:intaroado/widgets/page_curl_reader.dart';
import 'package:intaroado/widgets/reading_block_view.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:pdfrx/pdfrx.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'localized_app.dart';

Uint8List _docx(String text) {
  final archive = Archive();
  archive.add(
    ArchiveFile.bytes(
      'word/document.xml',
      utf8.encode(
        '<w:document><w:body><w:p><w:r><w:t>$text</w:t></w:r></w:p></w:body></w:document>',
      ),
    ),
  );
  return ZipEncoder().encodeBytes(archive);
}

Future<void> _saveProgress(NovelBook book, ParsedNovel novel) async {
  final chapter = novel.chapters.length - 1;
  await NovelService.saveProgress(
    book.id,
    chapter: chapter,
    sentenceIndex: 0,
    wordIndex: 1,
    total: novel.chapters.length,
    chapterTitle: novel.chapters[chapter].title,
    percent: 97.5,
  );
  await NovelService.saveLastReadBookId(book.id);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory cache;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final root = await Directory.systemTemp.createTemp('novel-formats-');
    final documents = await root.createTemp('docs-');
    cache = await root.createTemp('cache-');
    final previousPath = Pdfrx.cacheDirectoryPath;
    Pdfrx.cacheDirectoryPath = cache.path;
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      channel,
      (call) async => switch (call.method) {
        'getApplicationDocumentsDirectory' => documents.path,
        'getApplicationCacheDirectory' => cache.path,
        _ => throw MissingPluginException(call.method),
      },
    );
    addTearDown(() async {
      messenger.setMockMethodCallHandler(channel, null);
      Pdfrx.cacheDirectoryPath = previousPath;
      await root.delete(recursive: true);
    });
  });

  testWidgets('DOCX 沿用阅读设置，可在左右滑动、滚动和仿真之间切换', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 720));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final book = await tester.runAsync(
      () => NovelService.importBook(
        bytes: _docx('图文阅读测试。' * 60),
        fileName: '内容.docx',
      ),
    );
    await tester.pumpWidget(localizedApp(NovelReaderPage(book: book!)));
    final pages = find.byType(NovelCurlReader);
    for (var i = 0; i < 150 && pages.evaluate().isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 40));
    }
    expect(tester.widget<NovelCurlReader>(pages).settings.pageTurnMode, 0);
    await tester.tap(pages);
    await tester.pumpAndSettle();

    Future<void> choose(String section, String label) async {
      await tester.tap(find.text(section));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(16, 80));
      await tester.pumpAndSettle();
    }

    await choose('字体', '宽松');
    expect(tester.widget<NovelCurlReader>(pages).settings.lineSpacingIndex, 2);
    await choose('外观', '上下滑动');
    expect(pages, findsNothing);
    expect(
      tester
          .widget<ReadingBlockView>(find.byType(ReadingBlockView).first)
          .settings
          .lineSpacingIndex,
      2,
    );
    await choose('外观', '仿真翻页');
    expect(tester.widget<NovelCurlReader>(pages).settings.pageTurnMode, 2);
    await choose('外观', '左右滑动');
    expect(tester.widget<NovelCurlReader>(pages).settings.pageTurnMode, 0);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    expect(await NovelService.loadPageTurnMode(), 0);
    expect(await NovelService.loadLineSpacingIndex(), 2);
    expect(await NovelService.loadProgress(book.id), isNotNull);
  });

  test('旧版 TXT 进度仍按原路径恢复', () async {
    const id = 'file:/novels/旧书.txt';
    SharedPreferences.setMockInitialValues({
      'novel_progress_$id': '{"chapter":3,"fraction":0.5,"total":10}',
    });
    final progress = await NovelService.loadProgress(id);
    expect(progress?.chapter, 3);
    expect(progress?.percent, 35);
  });

  test('不再将未知格式改名成 TXT 导入', () async {
    await expectLater(
      NovelService.importBook(bytes: Uint8List(8), fileName: 'bad.exe'),
      throwsFormatException,
    );
  });

  test('同名导入保留原书和进度，删除副本不影响原书', () async {
    Future<NovelBook> add(String text) =>
        NovelService.importBook(bytes: _docx(text), fileName: '书籍.DOCX');
    final first = await add('甲');
    await _saveProgress(first, await NovelService.load(first));
    final second = await add('乙');
    expect(first.id, isNot(second.id));
    expect(
      (await NovelService.listBooks()).map((book) => book.id),
      unorderedEquals([first.id, second.id]),
    );
    expect(NovelService.chapterText(await NovelService.load(first), 0), '甲');
    expect(NovelService.chapterText(await NovelService.load(second), 0), '乙');
    expect(await NovelService.loadProgress(second.id), isNull);
    await _saveProgress(second, await NovelService.load(second));
    expect(await NovelService.loadReplacedReadBookIds(), [first.id]);
    expect(await NovelService.deleteBook(second), isNull);
    expect(await NovelService.loadProgress(second.id), isNull);
    expect(await NovelService.loadLastReadBookId(), isNull);
    expect((await NovelService.listBooks()).single.id, first.id);
    expect((await NovelService.loadProgress(first.id))?.percent, 97.5);
    expect(await NovelService.deleteBook(first), isNull);
    expect(await NovelService.loadReplacedReadBookIds(), isEmpty);
  });

  test('损坏归档和中断的导入都回滚，保留已有同名书籍', () async {
    const name = '原书.docx';
    final bytes = _docx('原文');
    final book = await NovelService.importBook(bytes: bytes, fileName: name);
    await _saveProgress(book, await NovelService.load(book));
    // 保留正确文件头，让损坏归档进入解析阶段后触发回滚。
    for (final fileName in [name, '坏书.epub']) {
      await expectLater(
        NovelService.importBook(
          bytes: bytes.sublist(0, 10),
          fileName: fileName,
        ),
        throwsFormatException,
      );
    }
    await expectLater(
      NovelService.importStream(
        Stream.error(const FileSystemException()),
        name,
      ),
      throwsA(isA<FileSystemException>()),
    );
    expect((await NovelService.listBooks()).single.id, book.id);
    expect(await File(book.path).parent.list().map((e) => e.path).toList(), [
      book.path,
    ]);
    expect(await File(book.path).readAsBytes(), bytes);
    expect((await NovelService.loadProgress(book.id))?.percent, 97.5);
    expect(await NovelService.loadLastReadBookId(), book.id);
  });

  test('二次加载复用已解析的正文，缓存损坏时从原件重建', () async {
    final book = await NovelService.importBook(
      bytes: _docx('样文'),
      fileName: '缓存.docx',
    );
    final cached = await NovelFileStore.readCache(book.path, 'body');
    expect(cached, isNotEmpty);
    // 将缓存时间调早，避免依靠两个读写操作之间的实际耗时判断是否重写。
    final files = await cache
        .list(recursive: true)
        .where((e) => e is File)
        .toList();
    expect(files, isNotEmpty);
    final marker = DateTime.utc(2020);
    for (final file in files.cast<File>()) {
      await file.setLastModified(marker);
    }
    final reopened = (await NovelService.listBooks()).single;
    expect(
      NovelService.chapterText(await NovelService.load(reopened), 0),
      '样文',
    );
    for (final file in files.cast<File>()) {
      expect((await file.lastModified()).toUtc(), marker);
    }
    await NovelFileStore.writeCache(book.path, 'body', Uint8List(1));
    expect(NovelService.chapterText(await NovelService.load(book), 0), '样文');
    expect(await NovelFileStore.readCache(book.path, 'body'), cached);
    expect(await NovelService.deleteBook(book), isNull);
    expect(await cache.list(recursive: true).any((e) => e is File), isFalse);
  });

  // 样本未随源码提交时也能运行上面的独立测试。仅核对指定样本的章节或页数。
  const samples = <String, int?>{
    '重生回到1983当富翁.txt': null,
    '太白金星有点烦(马伯庸).epub': 39,
    '中新信托官网设计文档.docx': null,
    '卡台阿里云服务器采购 .docx': null,
    'APP测试工程师.pdf': 5,
    '初步认识金属雕刻过程.pdf': 17,
    '缠绕结纹理.pdf': 4,
    '电脑雕刻常用的刀具.pdf': 6,
  };
  final files = samples.keys
      .map((name) => File(p.join('assets', name)))
      .where((file) => file.existsSync())
      .toList();
  test('本地 ${files.length} 份样本流式导入、重开书架、二次加载及删除进度', () async {
    final books = <String, NovelBook>{};
    for (final file in files) {
      final name = p.basename(file.path);
      final book = await NovelService.importStream(file.openRead(), name);
      expect(book.format.name, p.extension(name).substring(1));
      expect(book.title, isNotEmpty);
      expect(book.author.toLowerCase(), isNot('apache poi'));
      expect(await File(book.path).length(), await file.length());
      if (book.format == BookFormat.pdf || book.format == BookFormat.epub) {
        expect(book.cover, isNotEmpty, reason: name);
      }
      books[book.id] = book;
    }
    final shelf = await NovelService.listBooks();
    expect(shelf.map((b) => b.id), unorderedEquals(books.keys));
    expect(shelf, hasLength(files.length));
    final prefs = await SharedPreferences.getInstance();
    for (final book in shelf) {
      final name = p.basename(book.path);
      final original = books[book.id]!;
      expect(book.title, original.title);
      expect(book.author, original.author);
      expect(book.cover, original.cover);
      final novel = await NovelService.load(book);
      final count = samples[name];
      expect(
        novel.chapters,
        count == null ? hasLength(greaterThan(1)) : hasLength(count),
        reason: name,
      );
      expect(NovelService.chapterText(novel, 1), isNotEmpty, reason: name);
      if (book.format != BookFormat.txt) {
        expect(await NovelFileStore.readCache(book.path, 'body'), isNotEmpty);
        final reopened = await NovelService.load(book);
        expect(
          reopened.chapters.map((c) => c.title),
          novel.chapters.map((c) => c.title),
        );
        expect(
          NovelService.chapterText(reopened, 1),
          NovelService.chapterText(novel, 1),
        );
      }
      await _saveProgress(book, novel);
      final progress = await NovelService.loadProgress(book.id);
      expect(progress?.chapter, novel.chapters.length - 1);
      expect(progress?.chapterTitle, novel.chapters.last.title);
      expect(progress?.wordIndex, 1);
      expect(progress?.percent, 97.5);
      if (book.format == BookFormat.pdf) {
        await prefs.setBool('novel_pdf_reflow_${book.id}', true);
      }
    }
    for (final book in shelf) {
      expect(await NovelService.deleteBook(book), isNull);
      expect(await File(book.path).exists(), isFalse);
      expect(await NovelService.loadProgress(book.id), isNull);
      expect(prefs.containsKey('novel_pdf_reflow_${book.id}'), isFalse);
    }
    expect(await NovelService.listBooks(), isEmpty);
    expect(await NovelService.loadLastReadBookId(), isNull);
    expect(await NovelService.loadReplacedReadBookIds(), isEmpty);
  }, skip: files.isEmpty);
}
