import 'package:flutter_test/flutter_test.dart';
import 'package:intaroado/services/app_theme.dart';
import 'package:intaroado/widgets/app_toast.dart';
import 'package:material_ui/material_ui.dart';

Future<void> pumpHost(
  WidgetTester tester,
  AppPalette palette,
  void Function(BuildContext context) onTriggered,
) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(palette),
      home: Scaffold(
        body: Center(
          child: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => onTriggered(context),
              child: const Text('trigger'),
            ),
          ),
        ),
      ),
    ),
  );
}

Color toastFill(WidgetTester tester) {
  final box = tester.widget<DecoratedBox>(
    find
        .descendant(
          of: find.byKey(const ValueKey('app-toast')),
          matching: find.byType(DecoratedBox),
        )
        .first,
  );
  return (box.decoration as BoxDecoration).color!;
}

void main() {
  testWidgets('Toast shows at top without icons, uses theme fill and auto hides', (
    tester,
  ) async {
    await pumpHost(
      tester,
      AppPalettes.spring,
      (context) => AppToast.show(context, '已保存'),
    );
    await tester.tap(find.text('trigger'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final toast = find.byKey(const ValueKey('app-toast'));
    expect(toast, findsOneWidget);
    expect(find.text('已保存'), findsOneWidget);
    expect(
      find.descendant(of: toast, matching: find.byType(Icon)),
      findsNothing,
    );
    expect(tester.getTopLeft(toast).dy, lessThan(80));
    expect(tester.getCenter(toast).dx, closeTo(400, 0.5));
    final textStyle = tester.widget<Text>(find.text('已保存')).style!;
    expect(textStyle.decoration, isNot(TextDecoration.underline));
    expect(
      DefaultTextStyle.of(tester.element(find.text('已保存'))).style.decoration,
      isNot(TextDecoration.underline),
    );
    expect(toastFill(tester).computeLuminance(), greaterThan(0.7));

    await tester.pump(const Duration(milliseconds: 2700));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    expect(toast, findsNothing);
  });

  testWidgets('Toast adapts to dark palette and supports action', (
    tester,
  ) async {
    var undone = false;
    await pumpHost(
      tester,
      AppPalettes.starry,
      (context) => AppToast.show(
        context,
        '角色不可用',
        actionLabel: '设置',
        onAction: () => undone = true,
      ),
    );
    await tester.tap(find.text('trigger'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(toastFill(tester).computeLuminance(), lessThan(0.35));
    expect(find.byKey(const ValueKey('app-toast-action')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('app-toast-action')));
    await tester.pump();
    expect(undone, isTrue);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    expect(find.byKey(const ValueKey('app-toast')), findsNothing);
  });
}
