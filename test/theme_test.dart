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
  await tester.pump(const Duration(seconds: 2));
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

Future<void> tapAndAnimate(WidgetTester tester, Finder target) async {
  await tester.tap(target);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump();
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
    },
  );

  testWidgets('Theme settings select mode and palettes', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    await openHome(tester, preferences);
    expect(currentMode(tester), ThemeMode.system);
    expect(find.byIcon(Icons.menu), findsNothing);

    await tapAndAnimate(tester, find.byKey(const ValueKey('nav-mine')));
    expect(find.textContaining('自动 · 元气早餐 / 建筑狂魔'), findsOneWidget);

    await tapAndAnimate(
      tester,
      find.byKey(const ValueKey('settings-theme-entry')),
    );
    expect(find.text('显示模式'), findsOneWidget);
    expect(find.text('跟随系统深色模式自动切换白天与夜晚主题。'), findsOneWidget);
    expect(find.text('元气早餐'), findsOneWidget);
    expect(find.text('建筑狂魔'), findsOneWidget);

    await tapAndAnimate(tester, find.byKey(const ValueKey('theme-mode-night')));
    expect(currentMode(tester), ThemeMode.dark);
    expect(preferences.getString('themeMode'), 'dark');
    expect(find.text('跟随系统深色模式自动切换白天与夜晚主题。'), findsNothing);

    await tapAndAnimate(
      tester,
      find.byKey(const ValueKey('theme-option-starry')),
    );
    expect(preferences.getString('nightThemeId'), 'starry');
    expect(currentMode(tester), ThemeMode.dark);

    await tapAndAnimate(tester, find.byKey(const ValueKey('theme-option-sky')));
    expect(preferences.getString('dayThemeId'), 'sky');
    expect(currentMode(tester), ThemeMode.light);

    final theme = tester.widget<MaterialApp>(find.byType(MaterialApp)).theme!;
    final palette = theme.extension<AppPalette>()!;
    expect(palette.id, 'sky');
    expect(palette.main, const Color(0xFF1976D2));

    await tapAndAnimate(tester, find.byKey(const ValueKey('theme-mode-auto')));
    expect(currentMode(tester), ThemeMode.system);
    expect(preferences.getString('themeMode'), 'system');
    expect(find.text('跟随系统深色模式自动切换白天与夜晚主题。'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('自动 · 蓝天白云 / 梵高《星空》'), findsOneWidget);
  });
}
