import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:intaroado/services/novel_service.dart';
import 'package:intaroado/services/reading_document.dart';
import 'package:intaroado/widgets/page_curl_reader.dart';
import 'package:intaroado/widgets/reader_settings.dart';
import 'package:intaroado/widgets/reading_block_view.dart';
import 'package:material_ui/material_ui.dart';

import 'localized_app.dart';

final _pixel = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8A'
  'AQUBAScY42YAAAAASUVORK5CYII=',
);

ParsedNovel _document(List<List<ReadingBlock>> chapters) {
  final sections = [
    for (final (index, blocks) in chapters.indexed)
      ReadingSection(title: 'Chapter $index', blocks: blocks),
  ];
  return ParsedNovel.fromDocument(ReadingDocument(sections: sections));
}

Widget _reader(
  ParsedNovel novel,
  List<NovelCurlPosition> log, {
  int mode = 0,
  int start = 0,
  double height = 480,
}) => localizedApp(
  Center(
    child: SizedBox(
      width: 360,
      height: height,
      child: NovelCurlReader(
        key: ValueKey((mode, start)),
        novel: novel,
        settings: ReaderSettings(pageTurnMode: mode),
        initialChapter: 0,
        initialSentence: start,
        initialWord: 0,
        onPosition: log.add,
        onToggleMenu: () => fail('媒体操作和翻页不应触发阅读菜单'),
      ),
    ),
  ),
);

void main() {
  testWidgets('横屏首段图片和章标题共用首页，不生成进度重复的纯标题页', (tester) async {
    final novel = _document([
      [ReadingBlock(image: _pixel)],
    ]);
    final positions = <NovelCurlPosition>[];
    await tester.pumpWidget(_reader(novel, positions, height: 280));
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsOneWidget);
    final rect = tester.getRect(find.byType(NovelCurlReader));
    await tester.tapAt(Offset(rect.left + 8, rect.center.dy));
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsOneWidget);
    expect(positions.length, 1);
  });

  testWidgets('水平翻页时前页跟手、后页静止，取消保留进度，前后翻页均可跨章', (tester) async {
    final novel = _document([
      [
        ReadingBlock(
          table: [
            ['第一张'],
          ],
        ),
      ],
      [
        ReadingBlock(
          table: [
            ['第二张'],
          ],
        ),
      ],
    ]);
    final positions = <NovelCurlPosition>[];
    await tester.pumpWidget(_reader(novel, positions));
    await tester.pumpAndSettle();
    final viewport = find.byType(NovelCurlReader);
    final original = tester.getTopLeft(find.text('第一张'));
    final drag = await tester.startGesture(tester.getCenter(viewport));
    await drag.moveBy(const Offset(-90, 0));
    await tester.pump();
    expect(tester.getTopLeft(find.text('第一张')), original.translate(-90, 0));
    expect(tester.getTopLeft(find.text('第二张')), original);
    expect(positions.last.chapter, 0);
    await drag.cancel();
    await tester.pumpAndSettle();
    expect(positions.last.chapter, 0);
    expect(find.text('第二张'), findsNothing);
    final slow = await tester.startGesture(tester.getCenter(viewport));
    await slow.moveBy(const Offset(-130, 0));
    await tester.pump(const Duration(milliseconds: 200));
    await slow.up();
    await tester.pumpAndSettle();
    expect(positions.last.chapter, 0);
    await tester.drag(viewport, const Offset(-250, 0));
    await tester.pumpAndSettle();
    expect(positions.last.chapter, 1);
    expect(find.text('第二张'), findsOneWidget);
    await tester.drag(viewport, const Offset(250, 0));
    await tester.pumpAndSettle();
    expect(positions.last.chapter, 0);
    expect(find.text('第一张'), findsOneWidget);
  });

  for (final mode in [0, 2]) {
    testWidgets('分页模式 $mode 可缩放图片、阅读完整表格和恢复媒体段落', (tester) async {
      final novel = _document([
        [
          ReadingBlock(image: _pixel),
          ReadingBlock(
            table: [
              for (var i = 0; i < 8; i++) ['行$i', '乙', '丙', '末列$i'],
            ],
          ),
        ],
      ]);
      final positions = <NovelCurlPosition>[];
      await tester.pumpWidget(_reader(novel, positions, mode: mode));
      await tester.pumpAndSettle();
      expect(find.byType(Image), findsOneWidget);
      await tester.tap(find.byType(Image));
      await tester.pumpAndSettle();
      expect(find.byType(InteractiveViewer), findsOneWidget);
      await tester.tap(find.byType(CloseButton));
      await tester.pumpAndSettle();
      expect(positions.last.sentence, 0);
      await tester.drag(find.byType(NovelCurlReader), const Offset(-250, 0));
      await tester.pumpAndSettle();
      expect(positions.last.sentence, 1);
      expect(find.text('行0'), findsOneWidget);
      await tester.tap(find.text('行0'));
      await tester.pumpAndSettle();
      expect(find.text('末列7'), findsOneWidget);
      await tester.tap(find.byType(CloseButton));
      await tester.pumpAndSettle();
      await tester.pumpWidget(_reader(novel, positions, mode: mode, start: 1));
      await tester.pumpAndSettle();
      expect(find.text('行0'), findsOneWidget);
      expect(find.byType(Image), findsNothing);
      expect(positions.last.sentence, 1);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('滚动模式保留字体与强调样式，表格宽度和图片高度受屏幕约束', (tester) async {
    const settings = ReaderSettings(
      fontSize: 24,
      themeIndex: 3,
      firstLineIndent: false,
      pageTurnMode: 1,
    );
    await tester.pumpWidget(
      localizedApp(
        ListView(
          children: [
            for (final block in [
              ReadingBlock(text: '强调', bold: true, italic: true),
              ReadingBlock(image: _pixel),
              ReadingBlock(
                table: [
                  ['说明', '字段'],
                  ['值'],
                ],
              ),
            ])
              ReadingBlockView(
                block: block,
                settings: settings,
                fontFamily: 'Ahem',
              ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    final style = tester.widget<Text>(find.text('强调')).style!;
    expect(style.fontWeight, FontWeight.bold);
    expect(style.fontStyle, FontStyle.italic);
    expect(style.color, settings.theme.text);
    expect(style.fontSize, 24);
    expect(style.fontFamily, 'Ahem');
    expect(find.text('值'), findsOneWidget);
    expect(tester.getSize(find.byType(Image)).height, lessThan(600));
    expect(tester.takeException(), isNull);
  });
}
