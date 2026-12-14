import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intaroado/main.dart' as app;
import 'package:intaroado/pages/image.dart';
import 'package:intaroado/pages/splash_screen.dart';

import 'localized_app.dart';

void main() {
  testWidgets('Startup opens the home page after the splash screen', (
    tester,
  ) async {
    await tester.pumpWidget(const app.MyApp());
    expect(find.byType(SplashScreen), findsOneWidget);
    expect(find.text('电话短信'), findsNothing);

    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(find.text('电话短信'), findsOneWidget);
    expect(find.byType(SplashScreen), findsNothing);
    expect(Navigator.of(tester.element(find.text('电话短信'))).canPop(), isFalse);
  });

  testWidgets('Gallery opens the selected copy of a repeated image', (
    tester,
  ) async {
    await tester.pumpWidget(localizedApp(const ImagePage()));
    final logos = find.image(const AssetImage('assets/logo.jpg'));
    expect(logos, findsNWidgets(2));

    await tester.tap(logos.last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('4 / 7'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.close));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('图片列表'), findsOneWidget);
  });

  testWidgets('GetWidget demo opens from the home drawer and shows its toast', (
    tester,
  ) async {
    await tester.pumpWidget(const app.MyApp());
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();

    await tester.tap(find.byIcon(Icons.menu));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(Drawer), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(Drawer), findsNothing);

    await tester.tap(find.byIcon(Icons.menu));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final demo = find.text('UI-GetWidget');
    await tester.scrollUntilVisible(
      demo,
      200,
      scrollable: find.descendant(
        of: find.byType(Drawer),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.tap(demo);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();

    await tester.tap(find.text('显示带图标的提示'));
    await tester.pump();
    expect(find.textContaining('1000 多个界面组件'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
  });
}
