import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intaroado/main.dart' as app;
import 'package:intaroado/pages/image.dart';
import 'package:intaroado/pages/splash_screen.dart';

void main() {
  testWidgets('Startup opens the home page after the splash screen', (
    tester,
  ) async {
    await tester.pumpWidget(const app.MyApp());
    expect(find.byType(SplashScreen), findsOneWidget);
    expect(find.text('首页'), findsNothing);

    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(find.text('首页'), findsOneWidget);
    expect(find.byType(SplashScreen), findsNothing);
    expect(Navigator.of(tester.element(find.text('首页'))).canPop(), isFalse);
  });

  testWidgets('Gallery opens the selected copy of a repeated image', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: ImagePage())),
    );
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

    await tester.tap(find.byIcon(Icons.dashboard));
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

    await tester.tap(find.text('Show Toast with trailing'));
    await tester.pump();
    expect(find.textContaining('1000+ UI components'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
  });
}
