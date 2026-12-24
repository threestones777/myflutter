import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intaroado/l10n/app_localizations.dart';
import 'package:intaroado/main.dart' as app;
import 'package:intaroado/pages/mine_page.dart';
import 'package:intaroado/services/greeting.dart';
import 'package:intaroado/services/splash_blessings.dart';
import 'package:intaroado/widgets/protruding_bottom_bar.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await SplashBlessings.load();
  });

  testWidgets('Startup opens the home page directly', (tester) async {
    await tester.pumpWidget(const app.MyApp());
    await tester.pump();
    expect(find.text('通讯'), findsOneWidget);
    expect(Navigator.of(tester.element(find.text('通讯'))).canPop(), isFalse);
  });

  testWidgets('Bottom bar bulge slides to whichever tab is selected', (
    tester,
  ) async {
    await tester.pumpWidget(const app.MyApp());
    await tester.pump();

    expect(find.byType(BottomNavigationBar), findsNothing);
    expect(find.byType(BottomAppBar), findsNothing);
    final bar = find.byType(ProtrudingBottomNav);
    expect(bar, findsOneWidget);

    final phone = find.byKey(const ValueKey('nav-phone-sms'));
    final mine = find.byKey(const ValueKey('nav-mine'));
    final novels = find.byKey(const ValueKey('nav-novels'));
    final indicator = find.byKey(const ValueKey('nav-active-button'));
    expect(phone, findsOneWidget);
    expect(mine, findsOneWidget);
    expect(novels, findsOneWidget);
    expect(indicator, findsOneWidget);

    double barTop() => tester.getTopLeft(bar).dy;
    double centerX(Finder finder) => tester.getCenter(finder).dx;
    void expectSameX(Finder a, Finder b) {
      expect(centerX(a), closeTo(centerX(b), 0.01));
    }

    // 默认选中「通讯」：圆形按钮在左侧凸起处。
    expectSameX(indicator, phone);
    expect(tester.getTopLeft(indicator).dy, lessThan(barTop()));
    expect(find.byTooltip('通讯'), findsOneWidget);

    // 切到「小说」：凸起和圆形按钮从左侧滑到右侧。
    await tester.tap(novels);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final toNovels = centerX(indicator);
    expect(toNovels, greaterThan(centerX(phone)));
    expect(toNovels, lessThan(centerX(novels)));
    expect(tester.getTopLeft(indicator).dy, lessThan(barTop()));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expectSameX(indicator, novels);
    expect(tester.getTopLeft(indicator).dy, lessThan(barTop()));
    expect(find.byTooltip('小说'), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsNothing);

    // 切到「我的」：滑到中间并显示我的页面。
    await tester.tap(mine);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final toMine = centerX(indicator);
    expect(toMine, lessThan(centerX(novels)));
    expect(toMine, greaterThan(centerX(mine)));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expectSameX(indicator, mine);
    expect(tester.getTopLeft(indicator).dy, lessThan(barTop()));
    expect(find.byType(MinePage), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsNothing);
    expect(find.byTooltip('我的'), findsOneWidget);

    // 切回「通讯」：滑回左侧。
    await tester.tap(phone);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(centerX(indicator), lessThan(centerX(mine)));
    expect(centerX(indicator), greaterThan(centerX(phone)));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expectSameX(indicator, phone);
    expect(find.byType(MinePage), findsNothing);
  });

  testWidgets('Mine tab shows profile, daily blessing and settings drawer', (
    tester,
  ) async {
    await tester.pumpWidget(const app.MyApp());
    await tester.pump();

    await tester.tap(find.byKey(const ValueKey('nav-mine')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(MinePage), findsOneWidget);
    final avatar = find.image(const AssetImage('assets/app_icon.png'));
    expect(avatar, findsOneWidget);
    expect(
      find.ancestor(of: avatar, matching: find.byType(ClipPath)),
      findsOneWidget,
    );
    expect(
      find.text(
        greetingForHour(
          DateTime.now().hour,
          lookupAppLocalizations(const Locale('zh')),
        ),
      ),
      findsOneWidget,
    );
    expect(find.text('今日祝福'), findsOneWidget);
    expect(find.byKey(const ValueKey('mine-blessing')), findsOneWidget);
    expect(find.textContaining('距元旦还有'), findsOneWidget);
    expect(find.text('销售总额'), findsNothing);
    expect(find.text('SAR 800,000.00'), findsNothing);
    final card = find.byKey(const ValueKey('mine-card'));
    expect(card, findsOneWidget);
    expect(
      find.descendant(of: card, matching: find.text('设置')),
      findsOneWidget,
    );
    expect(find.text('语言'), findsNothing);
    expect(find.text('主题'), findsNothing);
    expect(find.text('退出'), findsNothing);

    // 点击设置打开抽屉，语言、主题、退出位于抽屉内。
    await tester.tap(find.byKey(const ValueKey('mine-settings')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final drawer = find.byKey(const ValueKey('mine-settings-drawer'));
    expect(drawer, findsOneWidget);
    for (final entry in ['语言', '主题', '退出']) {
      expect(
        find.descendant(of: drawer, matching: find.text(entry)),
        findsOneWidget,
      );
    }

    await tester.tap(find.text('退出'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('您确定要退出应用吗？'), findsOneWidget);
    expect(find.byKey(const ValueKey('exit-cancel')), findsOneWidget);
    expect(find.byKey(const ValueKey('exit-confirm')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('exit-cancel')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('您确定要退出应用吗？'), findsNothing);
  });
}
