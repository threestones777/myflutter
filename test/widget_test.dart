import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intaroado/main.dart' as app;
import 'package:intaroado/pages/mine_page.dart';
import 'package:intaroado/pages/splash_screen.dart';
import 'package:intaroado/widgets/protruding_bottom_bar.dart';

void main() {
  testWidgets('Startup opens the home page after the splash screen', (
    tester,
  ) async {
    await tester.pumpWidget(const app.MyApp());
    expect(find.byType(SplashScreen), findsOneWidget);
    expect(find.text('通讯'), findsNothing);

    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(find.text('通讯'), findsOneWidget);
    expect(find.byType(SplashScreen), findsNothing);
    expect(Navigator.of(tester.element(find.text('通讯'))).canPop(), isFalse);
  });

  testWidgets('Bottom bar bulge slides to whichever tab is selected', (
    tester,
  ) async {
    await tester.pumpWidget(const app.MyApp());
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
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
    expect(find.byType(FloatingActionButton), findsOneWidget);
    expect(
      tester.getCenter(find.byType(FloatingActionButton)).dx,
      closeTo(tester.getCenter(bar).dx, 0.01),
    );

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

  testWidgets('Mine tab shows the profile header and only three entries', (
    tester,
  ) async {
    await tester.pumpWidget(const app.MyApp());
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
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
    expect(find.textContaining('王振磊'), findsOneWidget);
    expect(find.text('销售总额'), findsNothing);
    expect(find.text('SAR 800,000.00'), findsNothing);
    expect(find.byType(Card), findsOneWidget);
    final card = find.byType(Card);
    expect(
      find.descendant(of: card, matching: find.textContaining('王振磊')),
      findsNothing,
    );
    for (final entry in ['语言', '主题', '退出']) {
      expect(
        find.descendant(of: card, matching: find.text(entry)),
        findsOneWidget,
      );
    }
    for (final removed in [
      '个人资料',
      '照片',
      '聊天',
      '404',
      '一次性密码',
      '产品详情',
      '网页',
      '视频',
      'UI-GetWidget',
    ]) {
      expect(find.text(removed), findsNothing);
    }

    await tester.tap(find.text('退出'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('确认退出'), findsWidgets);
    expect(find.text('您确定要退出应用吗？'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('您确定要退出应用吗？'), findsNothing);
  });
}
