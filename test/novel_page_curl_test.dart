import 'package:flutter_test/flutter_test.dart';
import 'package:intaroado/services/novel_service.dart';
import 'package:intaroado/widgets/page_curl_reader.dart';
import 'package:intaroado/widgets/reader_settings.dart';
import 'package:material_ui/material_ui.dart';

import 'localized_app.dart';

ParsedNovel buildNovel() {
  final body = List<String>.generate(
    36,
    (i) => '第${i + 1}段：夜色渐深，窗外的风掠过树梢，桌上的书页被轻轻翻动。',
  ).join('\n');
  final firstTitle = '第一章 起风';
  final firstContentStart = firstTitle.length + 1;
  final secondTitle = '第二章 归途';
  final secondBody = List<String>.generate(
    30,
    (i) => '第二章第${i + 1}段：晨光落在石阶上，远处传来钟声，旅人沿着山路缓缓前行。',
  ).join('\n');
  final secondContentStart =
      firstContentStart + body.length + 1 + secondTitle.length + 1;
  final text =
      '$firstTitle\n$body\n$secondTitle\n$secondBody';
  return ParsedNovel(
    text: text,
    chapters: [
      NovelChapter(
        title: firstTitle,
        contentStart: firstContentStart,
        end: firstContentStart + body.length,
      ),
      NovelChapter(
        title: secondTitle,
        contentStart: secondContentStart,
        end: text.length,
      ),
    ],
  );
}

Future<void> pumpReader(
  WidgetTester tester, {
  required ParsedNovel novel,
  required ValueChanged<NovelCurlPosition> onPosition,
  NovelCurlReaderController? curlController,
  VoidCallback? onToggleMenu,
  Key? key,
  ReaderSettings settings = const ReaderSettings(pageTurnMode: 2),
  int initialChapter = 0,
  int initialSentence = 0,
  int initialWord = 0,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    localizedApp(
      NovelCurlReader(
        key: key,
        novel: novel,
        settings: settings,
        controller: curlController,
        initialChapter: initialChapter,
        initialSentence: initialSentence,
        initialWord: initialWord,
        onPosition: onPosition,
        onToggleMenu: onToggleMenu ?? () {},
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('仿真翻页按分页展示并在点击右侧后翻到下一页', (tester) async {
    final novel = buildNovel();
    final positions = <NovelCurlPosition>[];
    await pumpReader(tester, novel: novel, onPosition: positions.add);

    expect(find.byType(NovelCurlReader), findsOneWidget);
    expect(positions, isNotEmpty);
    expect(positions.last.chapter, 0);
    expect(positions.last.sentence, 0);

    final rect = tester.getRect(find.byType(NovelCurlReader));
    await tester.tapAt(Offset(rect.right - 30, rect.center.dy));
    await tester.pumpAndSettle();
    expect(positions.last.chapter, 0);
    expect(positions.last.sentence, greaterThan(0));

    final before = positions.last;
    await tester.drag(
      find.byType(NovelCurlReader),
      const Offset(-220, 0),
    );
    await tester.pumpAndSettle();
    expect(positions.last.sentence, greaterThan(before.sentence));

    final afterForward = positions.last;
    await tester.tapAt(Offset(rect.left + 30, rect.center.dy));
    await tester.pumpAndSettle();
    expect(positions.last.sentence, lessThan(afterForward.sentence));
  });

  testWidgets('拖动不足时松手回弹且不改变页码', (tester) async {
    final novel = buildNovel();
    final positions = <NovelCurlPosition>[];
    await pumpReader(tester, novel: novel, onPosition: positions.add);

    final before = positions.last;
    final rect = tester.getRect(find.byType(NovelCurlReader));
    final gesture = await tester.startGesture(
      Offset(rect.right - 60, rect.center.dy),
    );
    await gesture.moveBy(const Offset(-40, 0));
    await tester.pump(const Duration(milliseconds: 50));
    await gesture.moveBy(const Offset(-30, 0));
    await tester.pump(const Duration(milliseconds: 50));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(positions.last.chapter, before.chapter);
    expect(positions.last.sentence, before.sentence);
    expect(positions.last.word, before.word);
  });

  testWidgets('仿真翻页可跨章前后翻页并可通过控制器跳章', (tester) async {
    final novel = buildNovel();
    final positions = <NovelCurlPosition>[];
    final controller = NovelCurlReaderController();
    await pumpReader(
      tester,
      novel: novel,
      onPosition: positions.add,
      curlController: controller,
    );

    controller.openChapter(1, atEnd: true);
    await tester.pumpAndSettle();
    expect(positions.last.chapter, 1);
    expect(positions.last.sentence, greaterThan(0));

    controller.openChapter(1);
    await tester.pumpAndSettle();
    expect(positions.last.chapter, 1);
    expect(positions.last.sentence, 0);

    final rect = tester.getRect(find.byType(NovelCurlReader));
    await tester.tapAt(Offset(rect.left + 30, rect.center.dy));
    await tester.pumpAndSettle();
    expect(positions.last.chapter, 0);
    expect(positions.last.sentence, greaterThan(0));
  });

  testWidgets('点击中间区域切换工具栏，不触发翻页', (tester) async {
    final novel = buildNovel();
    final positions = <NovelCurlPosition>[];
    var menuCount = 0;
    await pumpReader(
      tester,
      novel: novel,
      onPosition: positions.add,
      onToggleMenu: () => menuCount++,
    );

    final before = positions.last;
    final rect = tester.getRect(find.byType(NovelCurlReader));
    await tester.tapAt(rect.center);
    await tester.pumpAndSettle();
    expect(menuCount, 1);
    expect(positions.last.sentence, before.sentence);
  });

  testWidgets('仿真翻页首行缩进会占用段首两字宽度并参与分页', (tester) async {
    final title = '第一章';
    final body = List<String>.filled(456, '字').join();
    final text = '$title\n$body';
    final novel = ParsedNovel(
      text: text,
      chapters: [
        NovelChapter(
          title: title,
          contentStart: title.length + 1,
          end: text.length,
        ),
      ],
    );

    final flushPositions = <NovelCurlPosition>[];
    await pumpReader(
      tester,
      key: const ValueKey('flush'),
      novel: novel,
      onPosition: flushPositions.add,
      settings: const ReaderSettings(
        pageTurnMode: 2,
        firstLineIndent: false,
      ),
    );
    final rect = tester.getRect(find.byType(NovelCurlReader));
    await tester.tapAt(Offset(rect.right - 30, rect.center.dy));
    await tester.pumpAndSettle();
    expect(flushPositions.last.word, 0);
    expect(flushPositions.length, 1);

    final indentPositions = <NovelCurlPosition>[];
    await pumpReader(
      tester,
      key: const ValueKey('indent'),
      novel: novel,
      onPosition: indentPositions.add,
      settings: const ReaderSettings(pageTurnMode: 2),
    );
    final indentRect = tester.getRect(find.byType(NovelCurlReader));
    await tester.tapAt(Offset(indentRect.right - 30, indentRect.center.dy));
    await tester.pumpAndSettle();
    expect(indentPositions.length, greaterThan(1));
    expect(indentPositions.last.word, greaterThan(0));
  });

  testWidgets('字号或主题变化后保持当前页位置并重新排版', (tester) async {
    final novel = buildNovel();
    final positions = <NovelCurlPosition>[];
    var settings = const ReaderSettings(pageTurnMode: 2);
    late StateSetter setOuterState;
    await tester.pumpWidget(
      localizedApp(
        StatefulBuilder(
          builder: (context, setState) {
            setOuterState = setState;
            return NovelCurlReader(
              novel: novel,
              settings: settings,
              initialChapter: 0,
              initialSentence: 0,
              initialWord: 0,
              onPosition: positions.add,
              onToggleMenu: () {},
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    final rect = tester.getRect(find.byType(NovelCurlReader));
    await tester.tapAt(Offset(rect.right - 30, rect.center.dy));
    await tester.pumpAndSettle();
    final sentence = positions.last.sentence;
    expect(sentence, greaterThan(0));

    setOuterState(() {
      settings = settings.copyWith(fontSize: 24, themeIndex: 3);
    });
    await tester.pumpAndSettle();
    expect(positions.last.chapter, 0);
    expect(positions.last.sentence, lessThanOrEqualTo(sentence));
    expect(tester.takeException(), isNull);

    final beforeIndentChange = positions.last.sentence;
    setOuterState(() {
      settings = settings.copyWith(firstLineIndent: false);
    });
    await tester.pumpAndSettle();
    expect(positions.last.chapter, 0);
    expect(positions.last.sentence, lessThanOrEqualTo(beforeIndentChange));
    expect(tester.takeException(), isNull);
  });
}
