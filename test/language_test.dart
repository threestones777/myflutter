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

void main() {
  testWidgets(
    'Cancel and dismiss keep Chinese; confirmation survives restart',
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
      expect(find.widgetWithText(ListTile, '中文'), findsOneWidget);
      expect(find.text('语言'), findsOneWidget);
      expect(find.text('主题'), findsOneWidget);

      await tapAndAnimate(tester, find.text('语言'));
      await tapAndAnimate(tester, find.text('English'));
      await tapAndAnimate(tester, find.text('取消'));
      expect(find.widgetWithText(ListTile, '中文'), findsOneWidget);
      expect(preferences.getString('languageCode'), isNull);

      await tapAndAnimate(tester, find.text('语言'));
      await tapAndAnimate(tester, find.text('English'));
      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.widgetWithText(ListTile, '中文'), findsOneWidget);
      expect(preferences.getString('languageCode'), isNull);

      await tapAndAnimate(tester, find.text('语言'));
      await tapAndAnimate(tester, find.text('English'));
      await tapAndAnimate(tester, find.text('确认'));
      expect(find.byType(Drawer), findsNothing);
      expect(find.widgetWithText(ListTile, 'Language'), findsOneWidget);
      expect(find.widgetWithText(ListTile, 'English'), findsOneWidget);
      expect(find.text('Comms'), findsOneWidget);
      expect(find.byTooltip('Me'), findsOneWidget);
      expect(find.text('Novels'), findsOneWidget);
      expect(find.text('GitHub users'), findsNothing);
      expect(find.text('Call blocker'), findsNothing);
      expect(find.text('Network control'), findsNothing);
      expect(preferences.getString('languageCode'), 'en');

      await tester.pumpWidget(const SizedBox.shrink());
      await preferences.reload();
      await openHome(tester, preferences);
      expect(find.text('Comms'), findsOneWidget);
      await tapAndAnimate(tester, find.byKey(const ValueKey('nav-mine')));
      await tapAndAnimate(tester, find.text('Language'));
      await tapAndAnimate(tester, find.text('中文'));
      await tapAndAnimate(tester, find.text('Confirm'));
      expect(find.widgetWithText(ListTile, '中文'), findsOneWidget);
      expect(preferences.getString('languageCode'), 'zh');
    },
  );
}
