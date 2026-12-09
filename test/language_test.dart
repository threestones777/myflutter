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
      expect(find.text('当前语言: 中文'), findsOneWidget);
      final menu = find.byIcon(Icons.menu);
      final navigation = find.byType(BottomNavigationBar);
      expect(find.byType(FloatingActionButton), findsOneWidget);
      expect(find.byTooltip('设置'), findsNothing);
      expect(
        tester.getCenter(menu).dx,
        greaterThan(tester.getCenter(navigation).dx),
      );
      expect(
        tester.getCenter(menu).dy,
        lessThan(tester.getTopLeft(navigation).dy),
      );

      await tapAndAnimate(tester, find.text('历史'));
      await tapAndAnimate(tester, menu);
      await tapAndAnimate(tester, find.widgetWithText(ListTile, '设置'));
      expect(find.text('设置'), findsOneWidget);
      expect(find.byType(ListTile), findsOneWidget);
      expect(find.widgetWithText(ListTile, '中文'), findsOneWidget);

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
      expect(find.text('Settings'), findsOneWidget);
      expect(find.widgetWithText(ListTile, 'English'), findsOneWidget);
      await tapAndAnimate(tester, find.byType(BackButton));
      expect(find.byType(Drawer), findsNothing);
      expect(find.text('Current language: English'), findsOneWidget);
      expect(tester.widget<TabBar>(find.byType(TabBar)).controller!.index, 1);
      expect(find.text('History'), findsOneWidget);
      expect(find.text('Home'), findsOneWidget);
      expect(find.text('GitHub users'), findsNothing);
      expect(find.text('Call blocker'), findsOneWidget);
      expect(preferences.getString('languageCode'), 'en');

      await tester.pumpWidget(const SizedBox.shrink());
      await preferences.reload();
      await openHome(tester, preferences);
      expect(find.text('Current language: English'), findsOneWidget);
      await tapAndAnimate(tester, menu);
      await tapAndAnimate(tester, find.widgetWithText(ListTile, 'Settings'));
      await tapAndAnimate(tester, find.text('Language'));
      await tapAndAnimate(tester, find.text('中文'));
      await tapAndAnimate(tester, find.text('Confirm'));
      expect(find.widgetWithText(ListTile, '中文'), findsOneWidget);
      expect(preferences.getString('languageCode'), 'zh');
    },
  );
}
