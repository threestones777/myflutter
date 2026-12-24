import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intaroado/main.dart';
import 'package:intaroado/pages/theme_provider.dart';
import 'package:intaroado/services/app_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> openHome(
  WidgetTester tester,
  SharedPreferences preferences,
) async {
  await tester.pumpWidget(MyApp(preferences: preferences));
  await tester.pump();
}

Future<void> tapAndAnimate(WidgetTester tester, Finder target) async {
  await tester.tap(target);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

ThemeMode currentMode(WidgetTester tester) =>
    tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode!;

void main() {
  test(
    'ThemeProvider defaults, persists and switches mode on selection',
    () async {
      SharedPreferences.setMockInitialValues({});
      final preferences = await SharedPreferences.getInstance();
      final provider = ThemeProvider(preferences);

      expect(provider.mode, ThemeMode.system);
      expect(provider.dayPalette.id, 'breakfast');
      expect(provider.nightPalette.id, 'concrete');
      expect(provider.isAuto, isTrue);

      await provider.setMode(ThemeMode.dark);
      expect(provider.mode, ThemeMode.dark);
      expect(preferences.getString('themeMode'), 'dark');

      await provider.selectDayPalette('sky');
      expect(provider.dayPalette.id, 'sky');
      expect(provider.mode, ThemeMode.light);
      expect(preferences.getString('dayThemeId'), 'sky');
      expect(preferences.getString('themeMode'), 'light');

      await provider.selectNightPalette('starry');
      expect(provider.nightPalette.id, 'starry');
      expect(provider.mode, ThemeMode.dark);
      expect(preferences.getString('nightThemeId'), 'starry');
      expect(preferences.getString('themeMode'), 'dark');

      await provider.selectDayPalette('concrete');
      await provider.selectNightPalette('sky');
      await provider.selectDayPalette('unknown');
      expect(provider.dayPalette.id, 'sky');
      expect(provider.nightPalette.id, 'starry');

      await provider.setMode(ThemeMode.system);
      expect(provider.isAuto, isTrue);
      expect(preferences.getString('themeMode'), 'system');

      await provider.selectDayPalette('spring');
      expect(provider.mode, ThemeMode.system);
      expect(preferences.getString('dayThemeId'), 'spring');
      expect(provider.dayPalette.nameZh, '春意盎然');
      expect(provider.dayPalette.main, const Color(0xFF558118));
      expect(provider.dayPalette.accent, const Color(0xFFCF2A64));

      final restored = ThemeProvider(preferences);
      expect(restored.mode, ThemeMode.system);
      expect(restored.dayPalette.id, 'spring');

      await preferences.setString('dayThemeId', 'maldives');
      expect(ThemeProvider(preferences).dayPalette.id, 'spring');
      expect(restored.nightPalette.id, 'starry');

      await provider.selectDayPalette('sky');
      await provider.selectNightPalette('starry');
      await provider.setMode(ThemeMode.dark);
      await provider.resetDefaults();
      expect(provider.mode, ThemeMode.system);
      expect(provider.dayPalette.id, 'breakfast');
      expect(provider.nightPalette.id, 'concrete');
      expect(preferences.getString('themeMode'), 'system');
      expect(preferences.getString('dayThemeId'), 'breakfast');
      expect(preferences.getString('nightThemeId'), 'concrete');
    },
  );

  testWidgets('Theme settings select mode and palettes', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    String? copied;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map)['text'] as String?;
      }
      return null;
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(SystemChannels.platform, null);
    });

    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    await openHome(tester, preferences);
    expect(currentMode(tester), ThemeMode.system);
    expect(find.byIcon(Icons.menu), findsNothing);

    await tapAndAnimate(tester, find.byKey(const ValueKey('nav-mine')));
    expect(find.text('设置'), findsOneWidget);
    expect(find.textContaining('自动 · 元气早餐 / 建筑狂魔'), findsNothing);

    // 在设置抽屉中打开主题设置。
    await tapAndAnimate(tester, find.byKey(const ValueKey('mine-settings')));
    expect(find.byKey(const ValueKey('mine-settings-drawer')), findsOneWidget);
    expect(find.textContaining('自动 · 元气早餐 / 建筑狂魔'), findsOneWidget);

    await tapAndAnimate(
      tester,
      find.byKey(const ValueKey('settings-theme-entry')),
    );
    expect(find.text('显示模式'), findsOneWidget);
    expect(find.text('主题只改变配色与壁纸，不改动布局、字号与图标语义；点击色值可复制'), findsOneWidget);
    // 自动模式展示全部主题。
    expect(
      find.byKey(const ValueKey('theme-option-breakfast')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('theme-option-concrete')), findsOneWidget);

    // 夜晚模式只显示夜晚主题。
    await tapAndAnimate(tester, find.byKey(const ValueKey('theme-mode-night')));
    expect(currentMode(tester), ThemeMode.dark);
    expect(preferences.getString('themeMode'), 'dark');
    expect(find.text('仅显示夜晚主题'), findsOneWidget);
    expect(find.byKey(const ValueKey('theme-option-breakfast')), findsNothing);
    expect(find.byKey(const ValueKey('theme-option-starry')), findsOneWidget);
    expect(find.text('夜晚主题 · 当前生效'), findsOneWidget);

    await tapAndAnimate(
      tester,
      find.byKey(const ValueKey('theme-option-starry')),
    );
    expect(preferences.getString('nightThemeId'), 'starry');
    expect(currentMode(tester), ThemeMode.dark);
    expect(find.text('已应用「梵高《星空》」· 夜晚主题'), findsOneWidget);

    // 白天模式只显示白天主题，并选择蓝天白云。
    await tapAndAnimate(tester, find.byKey(const ValueKey('theme-mode-day')));
    expect(find.text('仅显示白天主题'), findsOneWidget);
    expect(find.byKey(const ValueKey('theme-option-starry')), findsNothing);
    expect(find.byKey(const ValueKey('theme-option-sky')), findsOneWidget);

    await tapAndAnimate(tester, find.byKey(const ValueKey('theme-option-sky')));
    expect(preferences.getString('dayThemeId'), 'sky');
    expect(currentMode(tester), ThemeMode.light);
    expect(find.text('已应用「蓝天白云」· 白天主题'), findsOneWidget);

    final theme = tester.widget<MaterialApp>(find.byType(MaterialApp)).theme!;
    final palette = theme.extension<AppPalette>()!;
    expect(palette.id, 'sky');
    expect(palette.main, const Color(0xFF1976D2));
    expect(find.text('白天主题 · 当前生效'), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('theme-active-name'))).data,
      '蓝天白云',
    );

    // 自动模式恢复展示全部主题，并跟随系统外观。
    await tapAndAnimate(tester, find.byKey(const ValueKey('theme-mode-auto')));
    expect(currentMode(tester), ThemeMode.system);
    expect(preferences.getString('themeMode'), 'system');
    expect(find.text('已显示全部主题，跟随系统外观'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('theme-option-breakfast')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('theme-option-starry')), findsOneWidget);

    // 滚动到配色卡：点击色值复制，恢复默认主题。
    await tester.drag(
      find.byKey(const ValueKey('theme-sheet-list')),
      const Offset(0, -600),
    );
    await tester.pumpAndSettle();
    expect(find.text('全部主题 · 跟随系统（当前生效：白天主题）'), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('theme-active-name'))).data,
      '蓝天白云',
    );
    await tapAndAnimate(tester, find.byKey(const ValueKey('theme-token-main')));
    expect(copied, '#1976D2');
    expect(find.text('已复制 #1976D2'), findsOneWidget);

    await tapAndAnimate(tester, find.byKey(const ValueKey('theme-reset')));
    expect(find.text('已恢复默认主题'), findsOneWidget);
    expect(preferences.getString('themeMode'), 'system');
    expect(preferences.getString('dayThemeId'), 'breakfast');
    expect(preferences.getString('nightThemeId'), 'concrete');
    expect(currentMode(tester), ThemeMode.system);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('theme-active-name'))).data,
      '元气早餐',
    );

    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('显示模式'), findsNothing);
    expect(find.textContaining('自动 · 元气早餐 / 建筑狂魔'), findsNothing);
    await tapAndAnimate(tester, find.byKey(const ValueKey('mine-settings')));
    expect(find.textContaining('自动 · 元气早餐 / 建筑狂魔'), findsOneWidget);
  });
}
