import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intaroado/services/novel_service.dart';
import 'package:intaroado/services/system_fonts.dart';
import 'package:intaroado/widgets/reader_settings.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'localized_app.dart';

Future<void> openSettings(
  WidgetTester tester,
  ReaderSettingsSection section,
) async {
  var settings = await ReaderSettings.load();
  await tester.pumpWidget(localizedApp(const SizedBox.shrink()));
  unawaited(
    showReaderSettings(
      tester.element(find.byType(Scaffold)),
      section: section,
      settings: settings,
      onChanged: (next) {
        unawaited(next.saveChanges(settings));
        settings = next;
      },
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> tap(WidgetTester tester, Finder target) async {
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SystemFontsService.debugReset();
  });

  test('旧版保存的字号超出范围时限制到共用滑块的上下限', () async {
    await NovelService.saveFontSize(8);
    expect((await ReaderSettings.load()).fontSize, NovelService.minFontSize);
    await NovelService.saveFontSize(40);
    expect((await ReaderSettings.load()).fontSize, NovelService.maxFontSize);
  });

  testWidgets('字体面板支持按步调节、拖动字号和切换行距', (tester) async {
    await openSettings(tester, ReaderSettingsSection.font);
    expect(find.text('字体'), findsOneWidget);
    expect(find.text('翻页方式'), findsNothing);
    expect(find.text('背景'), findsNothing);

    final slider = find.byType(Slider);
    double size() => tester.widget<Slider>(slider).value;
    await tap(tester, find.byIcon(Icons.add));
    expect(size(), NovelService.defaultFontSize + 2);
    await tap(tester, find.byIcon(Icons.remove));
    expect(size(), NovelService.defaultFontSize);

    final width = tester.getSize(slider).width;
    await tester.drag(slider, Offset(width, 0));
    await tester.pumpAndSettle();
    expect(size(), NovelService.maxFontSize);
    await tap(tester, find.byIcon(Icons.add));
    expect(size(), NovelService.maxFontSize);
    await tester.drag(slider, Offset(-width, 0));
    await tester.pumpAndSettle();
    expect(size(), NovelService.minFontSize);
    await tap(tester, find.byIcon(Icons.remove));
    expect(size(), NovelService.minFontSize);

    for (final (index, label) in ['紧凑', '标准', '宽松'].indexed) {
      await tap(tester, find.text(label));
      expect(
        tester.getSemantics(find.text(label)),
        isSemantics(isSelected: true),
      );
      final saved = await ReaderSettings.load();
      expect(saved.lineSpacingIndex, index);
      expect(saved.fontSize, NovelService.minFontSize);
    }

    final flush = find.byKey(const ValueKey('reader-indent-flush'));
    final indent = find.byKey(const ValueKey('reader-indent-on'));
    expect(flush, findsOneWidget);
    expect(indent, findsOneWidget);
    expect(await NovelService.loadFirstLineIndent(), isTrue);
    expect(tester.getSemantics(indent), isSemantics(isSelected: true));
    expect(tester.getSemantics(flush), isSemantics(isSelected: false));

    await tap(tester, flush);
    expect((await ReaderSettings.load()).firstLineIndent, isFalse);
    expect(await NovelService.loadFirstLineIndent(), isFalse);
    expect(tester.getSemantics(flush), isSemantics(isSelected: true));

    await tap(tester, indent);
    expect((await ReaderSettings.load()).firstLineIndent, isTrue);
    expect(tester.getSemantics(indent), isSemantics(isSelected: true));
  });

  testWidgets('外观面板单独设置翻页方式和四种背景', (tester) async {
    await openSettings(tester, ReaderSettingsSection.appearance);
    expect(find.text('外观'), findsOneWidget);
    expect(find.text('字号'), findsNothing);
    expect(find.text('行距'), findsNothing);

    await tap(tester, find.text('上下滑动'));
    expect((await ReaderSettings.load()).pageTurnMode, 1);
    await tap(tester, find.text('仿真翻页'));
    expect((await ReaderSettings.load()).pageTurnMode, 2);
    expect(
      tester.getSemantics(find.text('仿真翻页')),
      isSemantics(isSelected: true),
    );
    for (final index in [1, 2, 3, 0]) {
      await tap(tester, find.byKey(ValueKey('reader-theme-$index')));
      final saved = await ReaderSettings.load();
      expect(saved.themeIndex, index);
      expect(saved.pageTurnMode, 2);
      expect(
        tester.widget<Text>(find.text('外观')).style?.color,
        saved.theme.text,
      );
    }
    await tap(tester, find.text('左右滑动'));
    expect((await ReaderSettings.load()).pageTurnMode, 0);
  });

  test('仿真翻页档位被限制在有效范围内', () {
    expect(const ReaderSettings().copyWith(pageTurnMode: 9).pageTurnMode, 2);
    expect(const ReaderSettings().copyWith(pageTurnMode: -1).pageTurnMode, 0);
    expect(const ReaderSettings().copyWith(pageTurnMode: 2).pageTurnMode, 2);
  });

  test('首行缩进默认开启并可单独保存', () async {
    expect(const ReaderSettings().firstLineIndent, isTrue);
    expect(await NovelService.loadFirstLineIndent(), isTrue);
    await NovelService.saveFirstLineIndent(false);
    expect((await ReaderSettings.load()).firstLineIndent, isFalse);
    await const ReaderSettings(firstLineIndent: false)
        .saveChanges(const ReaderSettings());
    expect((await ReaderSettings.load()).firstLineIndent, isFalse);
    await const ReaderSettings().saveChanges(
      const ReaderSettings(firstLineIndent: false),
    );
    expect((await ReaderSettings.load()).firstLineIndent, isTrue);
  });

  testWidgets('字体面板列出系统字体并可切换与恢复默认', (tester) async {
    const channel = MethodChannel('intaroado/system_fonts');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method != 'listFonts') return null;
      return [
        {
          'id': '/system/fonts/NotoSansCJK-Regular.ttc#2',
          'name': '思源黑体',
          'path': '/system/fonts/NotoSansCJK-Regular.ttc',
          'index': 2,
        },
        {
          'id': '/system/fonts/NotoSerifCJK-Regular.ttc#2',
          'name': '思源宋体',
          'path': '/system/fonts/NotoSerifCJK-Regular.ttc',
          'index': 2,
        },
      ];
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
      SystemFontsService.debugReset();
    });

    await openSettings(tester, ReaderSettingsSection.font);
    expect(find.text('默认'), findsOneWidget);
    expect(find.text('思源黑体'), findsOneWidget);
    expect(find.text('思源宋体'), findsOneWidget);
    expect(tester.getSemantics(find.text('默认')), isSemantics(isSelected: true));
    expect(
      tester.getSemantics(find.text('思源宋体')),
      isSemantics(isSelected: false),
    );

    const serifId = '/system/fonts/NotoSerifCJK-Regular.ttc#2';
    await tap(tester, find.byKey(const ValueKey('reader-font-$serifId')));
    expect((await ReaderSettings.load()).fontFamilyId, serifId);
    expect(
      tester.getSemantics(find.text('思源宋体')),
      isSemantics(isSelected: true),
    );
    expect(
      tester.getSemantics(find.text('默认')),
      isSemantics(isSelected: false),
    );

    await tap(tester, find.byKey(const ValueKey('reader-font-system')));
    expect((await ReaderSettings.load()).fontFamilyId, 'system');
    expect(tester.getSemantics(find.text('默认')), isSemantics(isSelected: true));
  });

  testWidgets('阅读设置恢复所有默认值并保存', (tester) async {
    await const ReaderSettings(
      fontSize: 23,
      lineSpacingIndex: 2,
      pageTurnMode: 1,
      firstLineIndent: false,
      themeIndex: 3,
      fontFamilyId: 'custom#0',
    ).saveChanges(const ReaderSettings());
    await openSettings(tester, ReaderSettingsSection.all);
    expect(tester.widget<Slider>(find.byType(Slider)).value, 23);
    expect(find.text('翻页方式'), findsOneWidget);
    await tester.ensureVisible(find.text('恢复默认'));
    await tester.pumpAndSettle();
    await tap(tester, find.text('恢复默认'));
    final saved = await ReaderSettings.load();
    expect(saved.fontSize, NovelService.defaultFontSize);
    expect(saved.lineSpacingIndex, 1);
    expect(saved.pageTurnMode, 0);
    expect(saved.firstLineIndent, isTrue);
    expect(saved.themeIndex, 0);
    expect(saved.fontFamilyId, 'system');
    expect(tester.widget<Slider>(find.byType(Slider)).value, saved.fontSize);
    expect(
      tester.getSemantics(find.text('左右滑动')),
      isSemantics(isSelected: true),
    );
  });
}
