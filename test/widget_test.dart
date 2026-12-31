import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intaroado/l10n/app_localizations.dart';
import 'package:intaroado/main.dart' as app;
import 'package:intaroado/pages/mine_page.dart';
import 'package:intaroado/services/greeting.dart';
import 'package:intaroado/services/splash_blessings.dart';
import 'package:intaroado/widgets/glass_bottom_bar.dart';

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

  testWidgets('重组组件树后我的和通讯仍只模糊底栏区域，小说保留折射', (tester) async {
    await tester.pumpWidget(const app.MyApp());
    await tester.pump();
    final blur = find.ancestor(
      of: find.byKey(const ValueKey('nav-glass-surface')),
      matching: find.byType(BackdropFilter),
    );
    for (final tab in ['mine', 'phone-sms', 'novels', 'mine']) {
      await tester.tap(find.byKey(ValueKey('nav-$tab')));
      // 只推进底栏的切换动画，页面内的循环动画会持续请求新帧。
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      if (tab == 'mine') {
        final reassembled = tester.binding.reassembleApplication();
        await tester.pump();
        await reassembled;
      }
      expect(tester.takeException(), isNull);
      expect(
        tester.widget<BackdropFilter>(blur).filterConfig,
        ImageFilterConfig.blur(
          sigmaX: 11,
          sigmaY: 11,
          bounded: tab != 'novels',
        ),
      );
    }
  });

  testWidgets('底栏图标和文字保持对齐，玻璃高光随选中项滑动', (tester) async {
    await tester.pumpWidget(const app.MyApp());
    await tester.pump();

    final bar = find.byType(GlassBottomBar);
    final lens = find.byKey(const ValueKey('nav-lens'));
    final tabs = [
      find.byKey(const ValueKey('nav-phone-sms')),
      find.byKey(const ValueKey('nav-mine')),
      find.byKey(const ValueKey('nav-novels')),
    ];
    const labels = ['通讯', '我的', '小说'];
    expect(bar, findsOneWidget);
    expect(lens, findsOneWidget);

    double centerX(Finder finder) => tester.getCenter(finder).dx;

    void checkLayout() {
      final bounds = tester.getRect(bar);
      final highlight = tester.getRect(lens);
      expect(highlight.top, greaterThanOrEqualTo(bounds.top));
      expect(highlight.bottom, lessThanOrEqualTo(bounds.bottom));
      double? iconY;
      double? labelY;
      for (final (i, tab) in tabs.indexed) {
        final icon = find.descendant(of: tab, matching: find.byType(Icon));
        final label = find.descendant(of: tab, matching: find.text(labels[i]));
        expect(icon, findsOneWidget);
        expect(label, findsOneWidget);
        expect(tester.getTopLeft(icon).dy, greaterThanOrEqualTo(bounds.top));
        expect(
          tester.getBottomLeft(label).dy,
          lessThanOrEqualTo(bounds.bottom),
        );
        iconY ??= tester.getCenter(icon).dy;
        labelY ??= tester.getCenter(label).dy;
        expect(tester.getCenter(icon).dy, closeTo(iconY, 0.5));
        expect(tester.getCenter(label).dy, closeTo(labelY, 0.5));
        expect(centerX(label), closeTo(centerX(icon), 0.5));
        expect(iconY, lessThan(labelY));
      }
    }

    void checkSelection(int selected) {
      checkLayout();
      expect(tester.widget<GlassBottomBar>(bar).boundedBackdrop, selected != 2);
      expect(centerX(lens), closeTo(centerX(tabs[selected]), 0.5));
      expect(find.byTooltip(labels[selected]), findsOneWidget);
      for (final (i, tab) in tabs.indexed) {
        expect(
          tester.getSemantics(tab),
          isSemantics(isSelected: i == selected),
        );
      }
    }

    checkSelection(0);
    for (final next in [2, 1, 0]) {
      final from = centerX(lens);
      final to = centerX(tabs[next]);
      await tester.tap(tabs[next]);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      checkLayout();
      expect(
        centerX(lens),
        inExclusiveRange(from < to ? from : to, from < to ? to : from),
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();
      checkSelection(next);
      expect(find.byType(MinePage), next == 1 ? findsOneWidget : findsNothing);
      expect(find.byType(FloatingActionButton), findsNothing);
    }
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
    expect(find.byKey(const ValueKey('mine-mobile-data')), findsOneWidget);
    expect(find.byKey(const ValueKey('holiday-countdown')), findsOneWidget);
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
    final settings = find.byKey(const ValueKey('mine-settings'));
    await tester.ensureVisible(settings);
    await tester.pump();
    await tester.tap(settings);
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
