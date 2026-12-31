import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intaroado/pages/pdf_reader.dart';
import 'package:intaroado/services/novel_service.dart';
import 'package:intaroado/services/pdf_book.dart';
import 'package:intaroado/widgets/page_curl_reader.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'localized_app.dart';

// Include a text page with an outline followed by an image-only (drawn rectangle)
// page. Build the cross-reference table so this is valid without parser repair.
String _twoPages() {
  String stream(String commands) =>
      '<< /Length ${commands.length} >>\nstream\n$commands\nendstream';
  final objects = [
    '<< /Type /Catalog /Pages 2 0 R /Outlines 8 0 R >>',
    '<< /Type /Pages /Kids [3 0 R 4 0 R] /Count 2 /MediaBox [0 0 420 620] >>',
    '<< /Type /Page /Parent 2 0 R /Resources << /Font << /F1 5 0 R >> >> /Contents 6 0 R >>',
    '<< /Type /Page /Parent 2 0 R /Resources << >> /Contents 7 0 R >>',
    '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>',
    stream('BT /F1 16 Tf 25 400 Td (Test paragraph.) Tj ET'),
    stream('0 0 1 rg 25 25 50 50 re f'),
    '<< /Type /Outlines /First 9 0 R /Last 9 0 R /Count 1 >>',
    '<< /Title (Introduction) /Parent 8 0 R /Dest [3 0 R /Fit] >>',
  ];
  final pdf = StringBuffer('%PDF-1.4\n');
  final starts = <int>[];
  for (final (index, object) in objects.indexed) {
    starts.add(pdf.length);
    pdf.writeln('${index + 1} 0 obj\n$object\nendobj');
  }
  final xref = pdf.length;
  pdf.writeln('xref\n0 ${objects.length + 1}\n0000000000 65535 f ');
  for (final position in starts) {
    pdf.writeln("${position.toString().padLeft(10, '0')} 00000 n ");
  }
  pdf.writeln('trailer\n<< /Size ${objects.length + 1} /Root 1 0 R >>');
  pdf.writeln('startxref\n$xref\n%%EOF');
  return pdf.toString();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() {
    Pdfrx.cacheDirectoryPath = Directory.systemTemp.path;
  });

  test('PDF 重排按页保留目录、正文和无文字页面，封面可解码', () async {
    final dir = await Directory.systemTemp.createTemp('reader-pdf-');
    addTearDown(() => dir.delete(recursive: true));
    final file = await File('${dir.path}/example.pdf')
        .writeAsString(_twoPages());
    final doc = await parsePdf(file.path);
    expect(doc.sections, hasLength(2));
    expect(doc.sections.first.title, 'Introduction');
    expect(doc.sections.first.blocks.single.text, 'Test paragraph.');
    expect(doc.sections.last.title, '2');
    expect(doc.sections.last.blocks, isEmpty);
    final cover = await pdfCover(file.path);
    final codec = await ui.instantiateImageCodec(cover!);
    addTearDown(codec.dispose);
    final frame = await codec.getNextFrame();
    addTearDown(frame.image.dispose);
    expect(frame.image.height, 480);
    expect(frame.image.width, lessThan(frame.image.height));
  });

  testWidgets('PDF 原版翻页、方向切换、目录跳转和阅读进度恢复', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await NovelService.saveThemeIndex(3);
    await tester.binding.setSurfaceSize(const Size(360, 720));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final dir = Directory.systemTemp.createTempSync('reader-pdf-');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/example.pdf')
      ..writeAsStringSync(_twoPages());
    final book = NovelBook(
      id: 'two',
      path: file.path,
      title: 'Example',
      author: '',
    );
    var ready = 0;
    var exited = false;
    final reader = localizedApp(
      PdfReaderPage(
        book: book,
        onReady: () => ready++,
        onExit: () async => exited = true,
      ),
    );
    // PDFium 使用原生工作线程，需让出测试的虚拟时钟以便异步渲染。
    Future<void> until(Finder finder) async {
      for (var i = 0; i < 200 && finder.evaluate().isEmpty; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(finder, findsOneWidget);
    }

    await tester.pumpWidget(reader);
    await until(find.text('1 / 2'));
    expect(ready, 1);
    expect(SystemChrome.latestStyle!.statusBarIconBrightness, Brightness.light);
    expect(
      tester.widget<PdfViewer>(find.byType(PdfViewer)).params.paging,
      isNotNull,
    );
    await tester.tap(find.byType(PdfViewer));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text('阅读模式'), findsNothing);
    expect(SystemChrome.latestStyle!.statusBarIconBrightness, Brightness.light);
    await tester.tap(find.byType(PdfViewer));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text('阅读模式'), findsOneWidget);
    await tester.tap(find.byTooltip('下一页'));
    await until(find.text('2 / 2'));
    expect((await NovelService.loadProgress(book.id))?.chapter, 1);
    await tester.tap(find.byTooltip('上下滑动'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<PdfViewer>(find.byType(PdfViewer)).params.paging,
      isNull,
    );
    await tester.tap(find.byTooltip('返回'));
    await tester.pump();
    expect(exited, isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpWidget(reader);
    await until(find.text('2 / 2'));
    expect(ready, 2);
    await tester.tap(find.text('阅读模式'));
    await until(find.byType(NovelCurlReader));
    expect(SystemChrome.latestStyle!.statusBarIconBrightness, Brightness.light);
    final reflow = tester.widget<NovelCurlReader>(find.byType(NovelCurlReader));
    expect(reflow.initialChapter, 1);
    expect(reflow.emptyLabel, contains('没有可提取的文字'));
    await tester.tap(find.byType(NovelCurlReader));
    await tester.pumpAndSettle();
    await tester.tap(find.text('原版'));
    await until(find.byType(PdfViewer));
    await until(find.text('2 / 2'));
    expect(ready, 2);
    await tester.tap(find.byTooltip('目录'));
    await until(find.text('Introduction'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Introduction'));
    await until(find.text('1 / 2'));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  for (final sample in {
    'APP测试工程师.pdf': 5,
    '初步认识金属雕刻过程.pdf': 17,
    '缠绕结纹理.pdf': 4,
    '电脑雕刻常用的刀具.pdf': 6,
  }.entries) {
    final path = 'assets/${sample.key}';
    if (!File(path).existsSync()) continue;
    test('本地 PDF ${sample.key} 的每页均可提取文本并生成首图', () async {
      final doc = await parsePdf(path);
      expect(doc.sections, hasLength(sample.value));
      for (final page in doc.sections) {
        expect(page.blocks.map((b) => b.text).join().trim(), isNotEmpty);
      }
      expect(
        doc.sections.expand((s) => s.blocks).map((b) => b.text).join(),
        matches(RegExp(r'[一-鿿]')),
      );
      expect(await pdfCover(path), isNotEmpty);
    });
  }
}
