import 'package:flutter_test/flutter_test.dart';
import 'package:intaroado/l10n/app_localizations.dart';
import 'package:intaroado/pages/holiday_sheet.dart';
import 'package:intaroado/services/holiday_calendar.dart';
import 'package:intaroado/widgets/mobile_data_card.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'localized_app.dart';

Finder _key(String suffix) => find.byKey(ValueKey('holiday-$suffix'));

Finder _inRow(String row, String text) =>
    find.descendant(of: _key(row), matching: find.text(text));

Future<void> _open(
  WidgetTester tester,
  DateTime now, {
  Size size = const Size(390, 844),
}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(localizedApp(MobileDataCard(now: now)));
  await tester.pumpAndSettle();
  await tester.tap(_key('countdown'));
  await tester.pumpAndSettle();
  expect(find.text('法定节假日'), findsOneWidget);
}

Future<void> _swipe(WidgetTester tester, double dx) async {
  await tester.drag(_key('years'), Offset(dx, 0));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('年底卡片指向次年，弹窗仍从今年的七个节日开始，左右滑动切换年份', (tester) async {
    await _open(tester, DateTime(2026, 12, 31, 23, 59));
    expect(find.text('2026年'), findsOneWidget);
    for (final holiday in StatutoryHoliday.values) {
      expect(_key('2026-${holiday.name}'), findsOneWidget);
    }
    await _swipe(tester, -310);
    expect(find.text('2027年'), findsOneWidget);
    expect(_inRow('2027-newYear', '还有 1 天'), findsOneWidget);
    expect(_inRow('2027-newYear', '无需补班'), findsOneWidget);
    expect(_inRow('2027-springFestival', '2月5日 – 2月13日'), findsOneWidget);
    expect(_inRow('2027-springFestival', '放假 9 天'), findsOneWidget);
    expect(
      _inRow('2027-springFestival', '补班 1月31日（周日）、2月14日（周日）'),
      findsOneWidget,
    );
    expect(_inRow('2027-dragonBoat', '放假 1 天'), findsOneWidget);
    await _swipe(tester, 310);
    expect(find.text('2026年'), findsOneWidget);
    await tester.tap(_key('previous'));
    await tester.pumpAndSettle();
    expect(find.text('2025年'), findsOneWidget);
    expect(_inRow('2025-midAutumn', '中秋国庆'), findsOneWidget);
    expect(_inRow('2025-midAutumn', '放假 8 天'), findsOneWidget);
    expect(find.text('10月1日 – 10月8日'), findsOneWidget);
    await tester.tap(_key('current'));
    await tester.pumpAndSettle();
    expect(find.text('2026年'), findsOneWidget);
  });

  testWidgets('窄屏区分已过和即将到来的节日，并可点箭头切换年份', (tester) async {
    await _open(tester, DateTime(2027, 1, 4), size: const Size(320, 568));
    expect(_inRow('2027-newYear', '已过 1 天'), findsOneWidget);
    expect(_inRow('2027-springFestival', '还有 32 天'), findsOneWidget);
    expect(
      tester.getBottomLeft(_key('2027-nationalDay')).dy,
      lessThanOrEqualTo(tester.getBottomLeft(_key('years')).dy + 0.1),
    );
    await tester.tap(_key('next'));
    await tester.pumpAndSettle();
    expect(find.text('2028年'), findsOneWidget);
    expect(find.textContaining('暂未收录'), findsOneWidget);
    expect(find.text('无需补班'), findsNothing);
    expect(find.textContaining('放假 '), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('调休延长的假期内标注假期中，补班日开始倒数下一节日', (tester) async {
    await _open(tester, DateTime(2027, 2, 13));
    expect(_inRow('2027-springFestival', '假期中'), findsOneWidget);
    await tester.pumpWidget(
      localizedApp(MobileDataCard(now: DateTime(2027, 2, 14))),
    );
    await tester.pumpAndSettle();
    expect(_inRow('2027-springFestival', '已过 1 天'), findsOneWidget);
    expect(_inRow('2027-qingming', '还有 48 天'), findsOneWidget);
  });

  testWidgets('元旦跨年连休和补班日期显示所属年份', (tester) async {
    await _open(tester, DateTime(2019, 1, 1));
    expect(_inRow('2019-newYear', '2018年12月30日 – 1月1日'), findsOneWidget);
    expect(_inRow('2019-newYear', '补班 2018年12月29日（周六）'), findsOneWidget);
  });

  testWidgets('窄屏英文显示单复数放假天数和补班星期', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        home: HolidaySheet(today: DateTime(2027, 2, 4)),
      ),
    );
    await tester.pumpAndSettle();
    expect(_inRow('2027-springFestival', '9 days off'), findsOneWidget);
    expect(
      _inRow('2027-springFestival', 'Work on Jan 31 (Sun), Feb 14 (Sun)'),
      findsOneWidget,
    );
    expect(_inRow('2027-midAutumn', '1 day off'), findsOneWidget);
    expect(_inRow('2027-midAutumn', 'No make-up workdays'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('跨年时已打开的今年列表跟随日期刷新，手动切换的年份保持不变', (tester) async {
    await _open(tester, DateTime(2026, 12, 31));
    await tester.pumpWidget(localizedApp(MobileDataCard(now: DateTime(2027))));
    await tester.pumpAndSettle();
    expect(_inRow('2027-newYear', '假期中'), findsOneWidget);
    await _swipe(tester, 310);
    await tester.pumpWidget(
      localizedApp(MobileDataCard(now: DateTime(2027, 1, 2))),
    );
    await tester.pumpAndSettle();
    expect(_inRow('2026-newYear', '已过 364 天'), findsOneWidget);
  });

  testWidgets('单日节日标注今天，滑动不会超出历表末年', (tester) async {
    await _open(tester, DateTime(lastHolidayYear, 1, 1));
    expect(_inRow('$lastHolidayYear-newYear', '今天'), findsOneWidget);
    await _swipe(tester, -310);
    expect(find.text('$lastHolidayYear年'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('历表首年不再向前翻页，横屏可上下滚动查看年末节日', (tester) async {
    await _open(tester, DateTime(firstHolidayYear), size: const Size(568, 320));
    await _swipe(tester, 440);
    expect(find.text('$firstHolidayYear年'), findsOneWidget);
    expect(tester.widget<IconButton>(_key('previous')).onPressed, isNull);
    await tester.drag(_key('years'), const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(_key('$firstHolidayYear-nationalDay').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
