import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intaroado/services/novel_service.dart';
import 'package:intaroado/services/system_fonts.dart';
import 'package:intaroado/widgets/reader_settings.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'localized_app.dart';

final class _PickedFont extends PlatformFile {
  @override
  String get name => 'font.ttf';
  @override
  Uri get uri => Uri.parse('content://picker/12');
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}

class _FontPicker extends FilePickerPlatform {
  @override
  Future<PlatformFile?> pickFile({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async => _PickedFont();
}

Future<void> openSettings(
  WidgetTester tester,
  ReaderSettingsSection section, {
  VoidCallback? onFontReplaced,
}) async {
  var settings = await ReaderSettings.load();
  await tester.pumpWidget(localizedApp(const SizedBox.shrink()));
  unawaited(
    showReaderSettings(
      tester.element(find.byType(Scaffold)),
      section: section,
      settings: settings,
      onFontReplaced: onFontReplaced,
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
    SystemFontsService.debugLoadFamily = (font) async => font.family;
  });

  tearDown(SystemFontsService.debugReset);

  testWidgets('阅读状态栏跟随四种纸色，隐藏时不保留顶部空白', (tester) async {
    addTearDown(tester.view.resetPadding);
    tester.view.padding = FakeViewPadding(
      top: 24 * tester.view.devicePixelRatio,
    );
    const body = SizedBox.expand(key: ValueKey('reader-body'));
    for (final theme in readerThemes) {
      await tester.pumpWidget(
        localizedApp(ReaderScaffold(theme: theme, body: body)),
      );
      final style = SystemChrome.latestStyle!;
      final night = theme == readerThemes.last;
      expect(
        style.statusBarIconBrightness,
        night ? Brightness.light : Brightness.dark,
      );
      expect(
        style.statusBarBrightness,
        night ? Brightness.dark : Brightness.light,
      );
      expect(tester.getTopLeft(find.byWidget(body)).dy, 24);
    }
    tester.view.resetPadding();
    await tester.pump();
    expect(tester.getTopLeft(find.byWidget(body)).dy, 0);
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
          'version': 'v1',
          'active': true,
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
    expect(find.text('跟随系统'), findsOneWidget);
    expect(find.text('思源黑体'), findsOneWidget);
    expect(find.text('思源宋体'), findsOneWidget);
    expect(find.text('导入字体'), findsOneWidget);
    for (final label in ['跟随系统', '思源黑体']) {
      expect(
        tester.widget<Text>(find.text(label)).style?.fontFamily,
        '/system/fonts/NotoSansCJK-Regular.ttc#2@v1',
      );
    }
    expect(
      tester.getSemantics(find.text('跟随系统')),
      isSemantics(isSelected: true),
    );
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
      tester.getSemantics(find.text('跟随系统')),
      isSemantics(isSelected: false),
    );

    await tap(tester, find.byKey(const ValueKey('reader-font-system')));
    expect((await ReaderSettings.load()).fontFamilyId, 'system');
    expect(
      tester.getSemantics(find.text('跟随系统')),
      isSemantics(isSelected: true),
    );
  });

  testWidgets('系统字体变化后刷新预览，隐藏内部代号和无法加载的字体', (tester) async {
    const channel = MethodChannel('intaroado/system_fonts');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    var revision = 1;
    messenger.setMockMethodCallHandler(
      channel,
      (call) async => [
        {
          'id': 'cnz#0',
          'name': 'CNZ',
          'path': '/cnz.ttf',
          'active': true,
          'activeOnly': true,
          'version': revision,
        },
        {'id': 'bad#0', 'name': '损坏字体', 'path': '/bad.ttf'},
        {'id': 'kai#0', 'name': '方正盛世楷体', 'path': '/kai.ttf'},
      ],
    );
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    SystemFontsService.debugLoadFamily = (font) async =>
        font.id == 'bad#0' ? null : font.family;
    await NovelService.saveFontFamily('cnz#0');
    await openSettings(tester, ReaderSettingsSection.font);
    final system = find.text('跟随系统');
    expect(tester.getSemantics(system), isSemantics(isSelected: true));
    expect(find.text('CNZ'), findsNothing);
    expect(find.text('损坏字体'), findsNothing);
    expect(tester.widget<Text>(system).style?.fontFamily, 'cnz#0@1');
    expect(await SystemFontsService.readerFamily('cnz#0'), 'cnz#0@1');
    expect(await SystemFontsService.readerFamily('bad#0'), 'cnz#0@1');
    revision++;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(system).style?.fontFamily, 'cnz#0@2');
    expect(await SystemFontsService.readerFamily('system'), 'cnz#0@2');
    await tap(tester, find.text('方正盛世楷体'));
    expect((await ReaderSettings.load()).fontFamilyId, 'kai#0');
    expect(await SystemFontsService.readerFamily('kai#0'), 'kai#0');
  });

  testWidgets('导入与系统同名的字体并覆盖更新，预览和正文同步刷新', (tester) async {
    const channel = MethodChannel('intaroado/system_fonts');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final original = FilePickerPlatform.instance;
    FilePickerPlatform.instance = _FontPicker();
    var revision = 0;
    var replacements = 0;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'importFont') {
        expect(call.arguments, {
          'uri': 'content://picker/12',
          'name': 'font.ttf',
        });
        revision++;
        return '方正姚体';
      }
      return [
        {
          'id': 'systemYao#0',
          'name': '方正姚体',
          'path': '/system/yao.ttf',
          'active': true,
          'activeOnly': revision > 0,
        },
        if (revision > 0)
          {
            'id': 'yao#0',
            'name': '方正姚体',
            'path': '/yao.ttf',
            'version': revision,
          },
      ];
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
      FilePickerPlatform.instance = original;
    });
    await openSettings(
      tester,
      ReaderSettingsSection.font,
      onFontReplaced: () => replacements++,
    );
    for (var i = 1; i <= 2; i++) {
      await tap(tester, find.text('导入字体'));
      expect((await ReaderSettings.load()).fontFamilyId, 'yao#0');
      expect(find.text('方正姚体'), findsOneWidget);
      expect(
        tester.widget<Text>(find.text('方正姚体')).style?.fontFamily,
        'yao#0@$i',
      );
      expect(await SystemFontsService.readerFamily('yao#0'), 'yao#0@$i');
      expect(await SystemFontsService.readerFamily('system'), 'systemYao#0');
      expect(replacements, i - 1);
    }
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
