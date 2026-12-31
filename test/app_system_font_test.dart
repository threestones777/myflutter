import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intaroado/main.dart';
import 'package:intaroado/services/novel_service.dart';
import 'package:intaroado/services/reading_document.dart';
import 'package:intaroado/services/splash_blessings.dart';
import 'package:intaroado/services/system_fonts.dart';
import 'package:intaroado/widgets/reader_settings.dart';
import 'package:intaroado/widgets/reading_block_view.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const channel = MethodChannel('intaroado/system_fonts');
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;

  setUpAll(SplashBlessings.load);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SystemFontsService.debugReset();
    SystemFontsService.debugLoadFamily = (font) async => font.family;
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    SystemFontsService.debugReset();
  });

  testWidgets('日夜界面和打开的菜单跟随系统切换，不改阅读器的自选字体', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var revision = 1;
    final calls = <String>[];
    final loads = <String>[];
    SystemFontsService.debugLoadFamily = (font) async {
      loads.add(font.family);
      return font.family;
    };
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      final system = {
        'id': 'phone#0',
        'name': '当前系统字体',
        'active': true,
        'activeOnly': true,
        'path': '/fonts/phone.ttf',
        'version': revision,
      };
      if (call.method == 'currentFont') return system;
      if (call.method == 'listFonts') {
        return [
          system,
          {'id': 'reader#0', 'name': '自选楷体', 'path': '/reader/kai.ttf'},
        ];
      }
      throw MissingPluginException();
    });
    await NovelService.saveFontFamily('reader#0');
    await tester.pumpWidget(
      MyApp(preferences: await SharedPreferences.getInstance()),
    );
    Future<void> settleTheme() async {
      // MaterialApp 的主题动画完成后，Material 的文本样式也会执行过渡。
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();
    }

    await settleTheme();
    String? rendered(String text) => tester
        .renderObject<RenderParagraph>(find.text(text))
        .text
        .style
        ?.fontFamily;
    void checkThemes(String expected) {
      final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
      for (final theme in [app.theme!, app.darkTheme!]) {
        expect(theme.textTheme.bodyMedium?.fontFamily, expected);
        expect(theme.primaryTextTheme.titleMedium?.fontFamily, expected);
        expect(theme.dialogTheme.titleTextStyle?.fontFamily, expected);
        expect(theme.dialogTheme.contentTextStyle?.fontFamily, expected);
      }
    }

    expect(calls, ['currentFont']);
    checkThemes('phone#0@1');
    expect(rendered('通讯'), 'phone#0@1');

    Future<void> tap(String key) async {
      await tester.tap(find.byKey(ValueKey(key)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump();
    }

    await tap('nav-mine');
    expect(rendered('今日祝福'), 'phone#0@1');
    await tester.ensureVisible(find.byKey(const ValueKey('mine-settings')));
    await tester.pump();
    await tap('mine-settings');
    expect(rendered('语言'), 'phone#0@1');
    revision = 2;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settleTheme();
    checkThemes('phone#0@2');
    expect(rendered('语言'), 'phone#0@2');
    expect(calls, ['currentFont', 'currentFont']);
    final settings = await ReaderSettings.load();
    expect(settings.fontFamilyId, 'reader#0');
    final custom = await SystemFontsService.readerFamily(
      settings.fontFamilyId,
      refresh: true,
    );
    expect(custom, 'reader#0');
    final system = await SystemFontsService.readerFamily('system');
    expect(system, 'phone#0@2');
    expect(loads, ['phone#0@1', 'phone#0@2', 'reader#0']);
    final theme = tester.widget<MaterialApp>(find.byType(MaterialApp)).theme;
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: Scaffold(
          body: Column(
            children: [
              const Text('普通界面'),
              ReadingBlockView(
                block: const ReadingBlock(text: '自选正文'),
                settings: settings.copyWith(firstLineIndent: false),
                fontFamily: custom,
              ),
              ReadingBlockView(
                block: const ReadingBlock(text: '跟随正文'),
                settings: const ReaderSettings(firstLineIndent: false),
                fontFamily: system,
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    expect(rendered('普通界面'), 'phone#0@2');
    expect(rendered('自选正文'), 'reader#0');
    expect(rendered('跟随正文'), 'phone#0@2');
  });

  testWidgets('系统不公开当前字体或字体加载失败时仍可使用默认界面', (tester) async {
    messenger.setMockMethodCallHandler(channel, (call) async => null);
    await tester.pumpWidget(const MyApp());
    await tester.pump();
    final fallback = tester
        .widget<MaterialApp>(find.byType(MaterialApp))
        .theme!
        .textTheme
        .bodyMedium
        ?.fontFamily;
    expect(find.text('通讯'), findsOneWidget);
    SystemFontsService.debugLoadFamily = (_) async => null;
    messenger.setMockMethodCallHandler(
      channel,
      (call) async => {
        'id': 'bad#0',
        'name': '不可读',
        'path': '/bad.ttf',
        'active': true,
      },
    );
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(
      tester
          .widget<MaterialApp>(find.byType(MaterialApp))
          .theme!
          .textTheme
          .bodyMedium
          ?.fontFamily,
      fallback,
    );
    expect(tester.takeException(), isNull);
  });
}
