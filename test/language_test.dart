import 'package:flutter_test/flutter_test.dart';
import 'package:intaroado/main.dart';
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

Future<void> openMineDrawer(WidgetTester tester) async {
  await tapAndAnimate(tester, find.byKey(const ValueKey('mine-settings')));
  expect(find.byKey(const ValueKey('mine-settings-drawer')), findsOneWidget);
}

Finder languageSubtitle(String text) => find.descendant(
  of: find.byKey(const ValueKey('mine-language')),
  matching: find.text(text),
);

void main() {
  testWidgets(
    'Language sheet applies immediately; dismiss keeps Chinese; choice survives restart',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final preferences = await SharedPreferences.getInstance();
      await openHome(tester, preferences);
      expect(find.byType(AppBar), findsNothing);
      expect(find.byTooltip('选择语言'), findsNothing);
      expect(find.text('通讯'), findsOneWidget);
      expect(find.byType(Drawer), findsNothing);
      expect(find.byIcon(Icons.menu), findsNothing);
      expect(find.byType(FloatingActionButton), findsNothing);
      expect(find.byTooltip('设置'), findsNothing);
      final phoneTab = find.byKey(const ValueKey('nav-phone-sms'));
      final mineTab = find.byKey(const ValueKey('nav-mine'));
      final novelsTab = find.byKey(const ValueKey('nav-novels'));
      expect(
        tester.getCenter(phoneTab).dx,
        lessThan(tester.getCenter(mineTab).dx),
      );
      expect(
        tester.getCenter(mineTab).dx,
        lessThan(tester.getCenter(novelsTab).dx),
      );
      expect(find.text('小说'), findsOneWidget);
      expect(find.text('我的'), findsOneWidget);
      expect(find.byTooltip('通讯'), findsOneWidget);

      await tapAndAnimate(tester, mineTab);
      expect(find.text('设置'), findsOneWidget);
      expect(find.text('语言'), findsNothing);
      expect(find.text('主题'), findsNothing);
      expect(find.byType(Drawer), findsNothing);

      // 打开设置抽屉，里面显示当前语言。
      await openMineDrawer(tester);
      expect(languageSubtitle('中文'), findsOneWidget);
      expect(find.text('语言'), findsOneWidget);
      expect(find.text('主题'), findsOneWidget);

      // 打开语言面板后直接返回，语言保持不变。
      await tapAndAnimate(tester, find.text('语言'));
      expect(find.text('切换后界面文案与日期格式随之更新'), findsOneWidget);
      expect(find.byKey(const ValueKey('language-option-zh')), findsOneWidget);
      expect(find.byKey(const ValueKey('language-option-en')), findsOneWidget);
      expect(find.byKey(const ValueKey('mine-settings-drawer')), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('切换后界面文案与日期格式随之更新'), findsNothing);
      expect(find.byKey(const ValueKey('mine-settings-drawer')), findsNothing);
      expect(preferences.getString('languageCode'), isNull);

      // 点击英文立即生效：面板关闭并提示。
      await openMineDrawer(tester);
      expect(languageSubtitle('中文'), findsOneWidget);
      await tapAndAnimate(tester, find.text('语言'));
      await tapAndAnimate(
        tester,
        find.byKey(const ValueKey('language-option-en')),
      );
      expect(find.text('切换后界面文案与日期格式随之更新'), findsNothing);
      expect(find.byType(Drawer), findsNothing);
      expect(find.text('Language switched to English'), findsOneWidget);
      expect(find.text('Comms'), findsOneWidget);
      expect(find.byTooltip('Me'), findsOneWidget);
      expect(find.text('Novels'), findsOneWidget);
      expect(find.text('GitHub users'), findsNothing);
      expect(find.text('Call blocker'), findsNothing);
      expect(find.text('Network control'), findsNothing);
      expect(preferences.getString('languageCode'), 'en');

      // 重新打开抽屉，语言摘要已变为 English。
      await openMineDrawer(tester);
      expect(languageSubtitle('English'), findsOneWidget);

      // 重启后保持英文，在面板中切回中文。
      await tester.pumpWidget(const SizedBox.shrink());
      await preferences.reload();
      await openHome(tester, preferences);
      expect(find.text('Comms'), findsOneWidget);
      await tapAndAnimate(tester, find.byKey(const ValueKey('nav-mine')));
      await openMineDrawer(tester);
      expect(find.text('Language'), findsOneWidget);
      await tapAndAnimate(tester, find.text('Language'));
      await tapAndAnimate(
        tester,
        find.byKey(const ValueKey('language-option-zh')),
      );
      expect(find.text('语言已切换为 中文'), findsOneWidget);
      expect(preferences.getString('languageCode'), 'zh');
      await openMineDrawer(tester);
      expect(languageSubtitle('中文'), findsOneWidget);
    },
  );
}
