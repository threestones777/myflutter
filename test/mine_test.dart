import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intaroado/l10n/app_localizations.dart';
import 'package:intaroado/pages/language_provider.dart';
import 'package:intaroado/pages/mine_page.dart';
import 'package:intaroado/pages/theme_provider.dart';
import 'package:intaroado/services/app_theme.dart';
import 'package:intaroado/services/backup_service.dart';
import 'package:intaroado/services/lunar_calendar.dart';
import 'package:intaroado/services/splash_blessings.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> pumpMine(
  WidgetTester tester, {
  required DateTime now,
  Locale locale = const Locale('zh'),
  AppPalette palette = AppPalettes.festive,
  Size size = const Size(390, 844),
  BackupService? backupService,
}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  SharedPreferences.setMockInitialValues({});
  final preferences = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => LanguageProvider(preferences)),
        ChangeNotifierProvider(create: (_) => ThemeProvider(preferences)),
      ],
      child: MaterialApp(
        key: UniqueKey(),
        locale: locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        theme: buildAppTheme(palette),
        home: Scaffold(
          endDrawer: MineSettingsDrawer(backupService: backupService),
          body: MinePage(now: now, notesStore: backupService?.notesStore),
        ),
      ),
    ),
  );
  await tester.pump();
}

// 返回一年中的第 dayNumber 天对应的日期，用于命中指定索引的祝福。
DateTime dateForDayNumber(int dayNumber) =>
    DateTime(2026, 1, 1).add(Duration(days: dayNumber - 1));

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await SplashBlessings.load();
  });

  group('农历换算', () {
    test('常见日期与边界', () {
      expect(
        lunarDateFor(DateTime(2026, 12, 23)),
        const LunarDate(year: 2026, month: 11, day: 15, isLeapMonth: false),
      );
      expect(
        lunarDateFor(DateTime(2026, 12, 23, 23, 59)),
        const LunarDate(year: 2026, month: 11, day: 15, isLeapMonth: false),
      );
      expect(
        lunarDateFor(DateTime(1900, 1, 31)),
        const LunarDate(year: 1900, month: 1, day: 1, isLeapMonth: false),
      );
      expect(
        lunarDateFor(DateTime(2100, 12, 31)),
        const LunarDate(year: 2100, month: 12, day: 1, isLeapMonth: false),
      );
    });

    test('春节与除夕', () {
      expect(
        lunarDateFor(DateTime(2024, 2, 10)),
        const LunarDate(year: 2024, month: 1, day: 1, isLeapMonth: false),
      );
      expect(
        lunarDateFor(DateTime(2025, 1, 29)),
        const LunarDate(year: 2025, month: 1, day: 1, isLeapMonth: false),
      );
      expect(
        lunarDateFor(DateTime(2026, 2, 16)),
        const LunarDate(year: 2025, month: 12, day: 29, isLeapMonth: false),
      );
      expect(
        lunarDateFor(DateTime(2026, 2, 17)),
        const LunarDate(year: 2026, month: 1, day: 1, isLeapMonth: false),
      );
    });

    test('闰月', () {
      expect(
        lunarDateFor(DateTime(2025, 7, 24)),
        const LunarDate(year: 2025, month: 6, day: 30, isLeapMonth: false),
      );
      expect(
        lunarDateFor(DateTime(2025, 7, 25)),
        const LunarDate(year: 2025, month: 6, day: 1, isLeapMonth: true),
      );
      expect(
        lunarDateFor(DateTime(2025, 8, 23)),
        const LunarDate(year: 2025, month: 7, day: 1, isLeapMonth: false),
      );
    });

    test('超出范围返回 null', () {
      expect(lunarDateFor(DateTime(1900, 1, 30)), isNull);
      expect(lunarDateFor(DateTime(1899, 12, 31)), isNull);
      expect(lunarDateFor(DateTime(2101, 1, 1)), isNull);
    });

    test('值相等与哈希', () {
      const a = LunarDate(year: 2026, month: 11, day: 15, isLeapMonth: false);
      const b = LunarDate(year: 2026, month: 11, day: 15, isLeapMonth: false);
      const c = LunarDate(year: 2026, month: 11, day: 15, isLeapMonth: true);
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(c));
    });
  });

  group('祝福数据', () {
    test('祝福池已扩充且字段完整', () {
      final entries = SplashBlessings.entries;
      expect(SplashBlessings.isLoaded, isTrue);
      expect(entries.length, greaterThanOrEqualTo(40));
      for (final entry in entries) {
        for (final value in [
          entry.wishZh,
          entry.wishEn,
          entry.quoteZh,
          entry.quoteEn,
          entry.fromZh,
          entry.fromEn,
        ]) {
          expect(value.trim(), isNotEmpty);
        }
      }
      expect(entries.map((e) => e.quoteZh).toSet().length, entries.length);
      expect(entries.map((e) => e.quoteEn).toSet().length, entries.length);
      expect(entries.map((e) => e.wishZh).toSet().length, entries.length);
      expect(entries.map((e) => e.wishEn).toSet().length, entries.length);
    });

    test('非法条目不进入祝福池', () {
      expect(SplashBlessing.fromJson(null), isNull);
      expect(SplashBlessing.fromJson('text'), isNull);
      expect(
        SplashBlessing.fromJson(<String, Object?>{'wish_zh': '愿'}),
        isNull,
      );
      final valid = <String, Object?>{
        'wish_zh': '愿',
        'wish_en': 'May',
        'quote_zh': '句',
        'quote_en': 'Line',
        'from_zh': '摘句',
        'from_en': 'Quote',
      };
      final parsed = SplashBlessing.fromJson(valid);
      expect(parsed, isNotNull);
      expect(parsed!.wish('zh'), '愿');
      expect(parsed.wish('en'), 'May');
      expect(parsed.quote('zh'), '句');
      expect(parsed.from('en'), 'Quote');
      expect(SplashBlessing.fromJson({...valid, 'quote_zh': '  '}), isNull);
      expect(SplashBlessing.fromJson({...valid, 'from_en': ''}), isNull);
    });

    test('forDay 按条目数循环', () {
      final entries = SplashBlessings.entries;
      expect(SplashBlessings.forDay(0), same(entries[0]));
      expect(SplashBlessings.forDay(entries.length), same(entries[0]));
      expect(SplashBlessings.forDay(entries.length + 3), same(entries[3]));
    });
  });

  testWidgets('我的页面展示日期问候与今日祝福', (tester) async {
    final entries = SplashBlessings.entries;
    final blessing = entries[357 % entries.length];
    await pumpMine(tester, now: DateTime(2026, 12, 23, 20, 30));
    expect(find.text('12月23日 星期三 · 农历冬月十五'), findsOneWidget);
    expect(find.text('晚上好，王振磊'), findsOneWidget);
    expect(find.text(blessing.wishZh), findsOneWidget);
    expect(find.text('今日祝福'), findsOneWidget);
    expect(find.text('2026 第 357 天'), findsOneWidget);
    expect(find.text('“${blessing.quoteZh}”'), findsOneWidget);
    expect(find.text('— ${blessing.fromZh}'), findsOneWidget);
    expect(find.text('宜'), findsNothing);
    expect(find.text('忌'), findsNothing);
    expect(find.text('幸运色'), findsNothing);
    expect(find.text('幸运数字'), findsNothing);
    expect(find.text('距元旦还有 9 天'), findsOneWidget);
    final rides = tester.getRect(
      find.byKey(const ValueKey('mine-ride-shortcuts')),
    );
    final data = tester.getRect(find.byKey(const ValueKey('mine-mobile-data')));
    expect(rides.top, greaterThan(data.bottom));
    expect(find.text('美团单车'), findsOneWidget);
    expect(find.text('哈啰骑行'), findsOneWidget);
    final notes = tester.getRect(
      find.byKey(const ValueKey('mine-quick-notes')),
    );
    expect(find.text('快速便签'), findsOneWidget);
    expect(notes.top, greaterThan(rides.bottom));
    expect(
      notes.bottom,
      lessThan(
        tester.getTopLeft(find.byKey(const ValueKey('mine-settings'))).dy,
      ),
    );
    expect(find.text('InTaroAdo'), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(tester.takeException(), isNull);
  });

  const rideChannel = MethodChannel('intaroado/ride_shortcuts');
  const meituanLink = 'imeituan://www.meituan.com/bike/home';
  const helloLink = 'hellobike://hellobike.com/hb/ride/page/home?isFlutter=1';

  testWidgets('点击骑行入口只向对应平台发送一次打开请求', (tester) async {
    final calls = <(String, Object?)>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(rideChannel, (call) async {
      calls.add((call.method, call.arguments));
      return true;
    });
    await pumpMine(tester, now: DateTime(2026, 12, 30));
    for (final provider in ['meituan', 'hello']) {
      await tester.tap(find.byKey(ValueKey('ride-$provider')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byKey(const ValueKey('app-toast')), findsNothing);
    }
    expect(calls, [('open', meituanLink), ('open', helloLink)]);
  });

  testWidgets('骑行页无法打开或平台异常时提示安装或更新对应应用', (tester) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(rideChannel, (call) async {
      if (call.arguments == helloLink) throw PlatformException(code: 'failed');
      return false;
    });
    await pumpMine(tester, now: DateTime(2026, 12, 30));
    for (final (provider, message) in [
      ('meituan', '无法打开美团单车，请安装或更新美团'),
      ('hello', '无法打开哈啰骑行，请安装或更新哈啰'),
    ]) {
      await tester.tap(find.byKey(ValueKey('ride-$provider')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text(message), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('app-toast')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('问候语随时间切换', (tester) async {
    final cases = <(int, String)>[
      (5, '夜深了，早点休息'),
      (6, '早上好，王振磊'),
      (10, '早上好，王振磊'),
      (11, '中午好，王振磊'),
      (13, '中午好，王振磊'),
      (14, '下午好，王振磊'),
      (17, '下午好，王振磊'),
      (18, '晚上好，王振磊'),
      (23, '晚上好，王振磊'),
    ];
    for (final (hour, greeting) in cases) {
      await pumpMine(tester, now: DateTime(2026, 12, 23, hour, 0));
      expect(find.text(greeting), findsOneWidget, reason: 'hour $hour');
    }
  });

  testWidgets('今日祝福按日期在祝福池中轮换', (tester) async {
    final entries = SplashBlessings.entries;
    final first = entries[1 % entries.length];
    final second = entries[2 % entries.length];
    final last = entries[365 % entries.length];
    expect(first.quoteZh, isNot(second.quoteZh));

    await pumpMine(tester, now: DateTime(2026, 1, 1, 9, 0));
    expect(find.text('2026 第 1 天'), findsOneWidget);
    expect(find.text('“${first.quoteZh}”'), findsOneWidget);
    expect(find.text(first.wishZh), findsOneWidget);
    expect(find.text('元旦假期中'), findsOneWidget);

    await pumpMine(tester, now: DateTime(2026, 1, 2, 9, 0));
    expect(find.text('“${second.quoteZh}”'), findsOneWidget);
    expect(find.text(second.wishZh), findsOneWidget);
    expect(find.text('元旦假期中'), findsOneWidget);
    expect(find.text('01.02'), findsOneWidget);

    await pumpMine(tester, now: DateTime(2025, 12, 31, 23, 0));
    expect(find.text('2025 第 365 天'), findsOneWidget);
    expect(find.text('“${last.quoteZh}”'), findsOneWidget);
    expect(find.text('距元旦还有 1 天'), findsOneWidget);
    expect(find.text('2026'), findsOneWidget);
    expect(find.text('01.01'), findsOneWidget);
  });

  testWidgets('节日卡片日期和假期状态随自然日更新', (tester) async {
    for (final (date, target, label) in [
      (DateTime(2026, 1, 4), '02.15', '距春节还有 42 天'),
      (DateTime(2026, 2, 15), '02.15', '春节假期中'),
      (DateTime(2027, 1, 2), '01.02', '元旦假期中'),
      (DateTime(2027, 1, 4), '02.05', '距春节还有 32 天'),
      (DateTime(2027, 2, 5), '02.05', '春节假期中'),
      (DateTime(2027, 2, 9), '02.09', '春节假期中'),
      (DateTime(2027, 2, 14), '04.03', '距清明节还有 48 天'),
      (DateTime(2025, 10, 8), '10.08', '中秋国庆假期中'),
      (DateTime(2027, 9, 15), '09.15', '今天是中秋节'),
      (DateTime(2031, 9, 30), '10.01', '距中秋国庆还有 1 天'),
    ]) {
      await pumpMine(tester, now: date, size: const Size(320, 568));
      expect(find.text(target), findsOneWidget);
      expect(find.text(label), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('英文环境展示英文我的页文案', (tester) async {
    final entries = SplashBlessings.entries;
    final blessing = entries[357 % entries.length];
    await pumpMine(
      tester,
      locale: const Locale('en'),
      now: DateTime(2026, 12, 23, 12, 0),
    );
    expect(
      find.text('Wednesday, Dec 23 · Lunar month 11, day 15'),
      findsOneWidget,
    );
    expect(find.text('Good afternoon, 王振磊'), findsOneWidget);
    expect(find.text(blessing.wishEn), findsOneWidget);
    expect(find.text('TODAY’S BLESSING'), findsOneWidget);
    expect(find.text('Quick notes'), findsOneWidget);
    expect(find.text('Day 357 of 2026'), findsOneWidget);
    expect(find.text('“${blessing.quoteEn}”'), findsOneWidget);
    expect(find.text('— ${blessing.fromEn}'), findsOneWidget);
    expect(find.text('Do'), findsNothing);
    expect(find.text('Avoid'), findsNothing);
    expect(find.text('Lucky color'), findsNothing);
    expect(find.text('Lucky number'), findsNothing);
    expect(find.text('9 days to New Year'), findsOneWidget);
    await pumpMine(
      tester,
      locale: const Locale('en'),
      now: DateTime(2027, 6, 8),
      size: const Size(320, 568),
    );
    expect(find.text('1 day to Dragon Boat Festival'), findsOneWidget);
    expect(find.text('06.09'), findsOneWidget);
    expect(find.text('Meituan Bike'), findsOneWidget);
    expect(find.text('Hello Bike'), findsOneWidget);
    final left = tester.getRect(find.byKey(const ValueKey('ride-meituan')));
    final right = tester.getRect(find.byKey(const ValueKey('ride-hello')));
    expect(left.right, lessThanOrEqualTo(right.left));
    expect(left.center.dy, closeTo(right.center.dy, .01));
    expect(left.width, closeTo(right.width, .01));
    expect(tester.takeException(), isNull);
  });

  testWidgets('全部主题下我的页都能正常排版', (tester) async {
    for (final palette in AppPalettes.all) {
      await pumpMine(
        tester,
        now: DateTime(2026, 12, 23, 20, 30),
        palette: palette,
      );
      expect(tester.takeException(), isNull, reason: palette.id);
    }
  });

  testWidgets('窄屏下我的页不溢出', (tester) async {
    await pumpMine(
      tester,
      now: DateTime(2026, 12, 23, 20, 30),
      size: const Size(320, 568),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('最长的中英文祝福在窄屏下不溢出', (tester) async {
    final entries = SplashBlessings.entries;
    int longestZh = 0;
    int longestEn = 0;
    for (var i = 0; i < entries.length; i++) {
      final entry = entries[i];
      final zhLength = entry.wishZh.length + entry.quoteZh.length;
      final enLength = entry.wishEn.length + entry.quoteEn.length;
      if (zhLength >
          entries[longestZh].wishZh.length +
              entries[longestZh].quoteZh.length) {
        longestZh = i;
      }
      if (enLength >
          entries[longestEn].wishEn.length +
              entries[longestEn].quoteEn.length) {
        longestEn = i;
      }
    }
    for (final (index, locale) in [
      (longestZh, const Locale('zh')),
      (longestEn, const Locale('en')),
    ]) {
      final dayNumber = index == 0 ? entries.length : index;
      await pumpMine(
        tester,
        locale: locale,
        now: dateForDayNumber(dayNumber),
        size: const Size(320, 568),
      );
      expect(
        find.text('“${entries[index].quote(locale.languageCode)}”'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull, reason: 'index $index');
    }
  });
}
