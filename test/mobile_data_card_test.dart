import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intaroado/services/mobile_data_plan.dart';
import 'package:intaroado/services/phone_sms_service.dart';
import 'package:intaroado/widgets/mobile_data_card.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'localized_app.dart';

Finder _key(String name) => find.byKey(ValueKey('mobile-data-$name'));

Future<void> _tap(WidgetTester tester, String name) async {
  await tester.ensureVisible(_key(name));
  await tester.pumpAndSettle();
  await tester.tap(_key(name));
  await tester.pumpAndSettle();
}

String _value(WidgetTester tester, String field) {
  final editable = find.descendant(
    of: _key(field),
    matching: find.byType(EditableText),
  );
  return tester.widget<EditableText>(editable).controller.text;
}

Future<void> _showCard(WidgetTester tester) async {
  await tester.pumpWidget(
    localizedApp(
      Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: MobileDataCard(now: DateTime(2026, 12, 28, 16)),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final calls = <MethodCall>[];
  late int todayRxMb;
  late int afterBytes;
  String? usageError;

  final selectedUsage = find.byKey(const ValueKey('usage-selected-value'));
  final grant = find.byKey(const ValueKey('usage-grant'));
  final retry = find.byKey(const ValueKey('usage-retry'));

  final actions = calls.where((call) => call.method != 'getDailyMobileUsage');

  Future<void> saveManual(double remainingGb) => MobileDataPlan(
    totalGb: 135,
    remainingGb: remainingGb,
    updatedAt: DateTime(2026, 12, 28, 14, 57),
    fromMonthStart: false,
  ).save();

  void seedOldSmsPlan() {
    SharedPreferences.setMockInitialValues({
      'mobile_data_auto_v1': true,
      'mobile_data_plan_v1': jsonEncode({
        'totalGb': 135,
        'remainingGb': 92.837,
        'updatedAt': DateTime(2026, 12, 28, 14, 57).millisecondsSinceEpoch,
        'usageAsOf': DateTime(2026, 12, 28).millisecondsSinceEpoch,
        'carrier': '10010',
      }),
    });
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    todayRxMb = 1024;
    afterBytes = 0;
    usageError = null;
    calls.clear();
    messenger.setMockMethodCallHandler(PhoneSmsService.channel, (call) async {
      calls.add(call);
      switch (call.method) {
        case 'getDailyMobileUsage':
          if (usageError != null) throw PlatformException(code: usageError!);
          const mb = 1024 * 1024;
          return [
            for (int day = 1; day <= 28; day++)
              {
                'date': '2026-12-${day.toString().padLeft(2, '0')}',
                'rxBytes': (day == 28 ? todayRxMb : 384) * mb,
                'txBytes': (day == 28 ? 512 : 128) * mb,
                if (day == 28 && call.arguments != null)
                  'afterBytes': afterBytes,
              },
          ];
        case 'openUsageAccessSettings':
          return null;
        default:
          throw MissingPluginException(call.method);
      }
    });
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(PhoneSmsService.channel, null);
    // 流量卡只能查系统用量和打开使用情况设置，禁止请求短信权限或访问收件箱。
    expect(
      actions.map((call) => call.method),
      everyElement('openUsageAccessSettings'),
    );
  });

  testWidgets('窄屏详情从今天滑到月初再返回，点柱切换日期且不重复查询', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await saveManual(92.837);
    await _showCard(tester);
    final details = tester.getCenter(_key('details'));
    final edit = tester.getCenter(_key('edit'));
    expect(details.dy, lessThan(edit.dy));
    expect(details.dx, closeTo(edit.dx, 1));
    expect(edit.dx, lessThan(tester.getCenter(find.text('剩余 92.837 GB')).dx));
    expect(calls.single.method, 'getDailyMobileUsage');
    expect(
      calls.single.arguments,
      DateTime(2026, 12, 28, 14, 57).millisecondsSinceEpoch,
    );

    await _tap(tester, 'details');
    expect(find.text('每日流量'), findsOneWidget);
    expect(find.text('本月已用 15 GB'), findsOneWidget);
    expect(_key('total'), findsNothing);
    expect(find.text('今天'), findsWidgets);
    expect(tester.widget<Text>(selectedUsage).data, '1.5 GB');
    final chart = find.byKey(const ValueKey('usage-timeline'));
    final first = find.byKey(const ValueKey('usage-day-2026-12-01'));
    final today = find.byKey(const ValueKey('usage-day-2026-12-28'));
    expect(today.hitTestable(), findsOneWidget);
    expect(first.hitTestable(), findsNothing);

    await tester.drag(chart, const Offset(1500, 0));
    await tester.pumpAndSettle();
    expect(first.hitTestable(), findsOneWidget);
    expect(today.hitTestable(), findsNothing);
    expect(
      tester.getCenter(first).dx,
      lessThan(tester.getCenter(find.text('12-02')).dx),
    );
    await tester.tap(first);
    await tester.pumpAndSettle();
    expect(find.text('2026-12-01'), findsOneWidget);
    expect(tester.widget<Text>(selectedUsage).data, '512 MB');
    await tester.drag(chart, const Offset(-1500, 0));
    await tester.pumpAndSettle();
    expect(today.hitTestable(), findsOneWidget);
    await tester.tap(today);
    await tester.pumpAndSettle();
    expect(find.text('2026-12-28'), findsOneWidget);
    expect(tester.widget<Text>(selectedUsage).data, '1.5 GB');
    expect(calls.single.method, 'getDailyMobileUsage');
    expect(tester.takeException(), isNull);
  });

  testWidgets('只设置总量就能按整月上下行计算余量，重启仍按原总量扣减', (tester) async {
    await _showCard(tester);
    await _tap(tester, 'edit');
    expect(_value(tester, 'remaining'), isEmpty);
    expect(find.text('自动计算'), findsOneWidget);
    for (final name in ['auto', 'monthly', 'sms']) {
      expect(_key(name), findsNothing);
    }
    for (final text in ['短信自动更新', '按本月用量计算', '从短信获取']) {
      expect(find.text(text), findsNothing);
    }
    expect(calls, isEmpty);
    await tester.enterText(_key('total'), '100');
    await _tap(tester, 'save');
    expect(find.text('剩余 85 GB'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('85%')), findsOneWidget);
    expect((await MobileDataPlan.load())!.fromMonthStart, isTrue);
    expect(calls.last.arguments, isNull);
    expect(actions, isEmpty);

    await tester.pumpWidget(const SizedBox.shrink());
    await _showCard(tester);
    expect(find.text('剩余 85 GB'), findsOneWidget);
    await _tap(tester, 'details');
    expect(find.text('本月已用 15 GB'), findsOneWidget);
    expect(tester.widget<Text>(selectedUsage).data, '1.5 GB');
  });

  testWidgets('旧短信套餐仅沿用总量，按整月用量计算且不再读取短信', (tester) async {
    seedOldSmsPlan();
    await _showCard(tester);
    expect(find.text('剩余 120 GB'), findsOneWidget);
    expect(calls.single.method, 'getDailyMobileUsage');
    expect(calls.single.arguments, isNull);
    await _tap(tester, 'edit');
    expect(_value(tester, 'total'), '135');
    expect(_value(tester, 'remaining'), isEmpty);
    expect(find.text('自动计算'), findsOneWidget);
    expect(find.byType(SwitchListTile), findsNothing);
    await _tap(tester, 'save');
    expect((await MobileDataPlan.load())!.fromMonthStart, isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
    await _showCard(tester);
    expect(find.text('剩余 120 GB'), findsOneWidget);
    expect(actions, isEmpty);
  });

  testWidgets('旧短信套餐缺少用量授权时不回退到历史短信余额', (tester) async {
    seedOldSmsPlan();
    usageError = 'permission_denied';
    await _showCard(tester);
    expect(find.text('授权查看余量'), findsOneWidget);
    expect(find.text('剩余 92.837 GB'), findsNothing);
    expect(calls.single.method, 'getDailyMobileUsage');
    expect(calls.single.arguments, isNull);
  });

  testWidgets('手动校准只扣新增消耗，重开保存不重复扣除，清空余量恢复按月计算', (tester) async {
    afterBytes = 512 * 1024 * 1024;
    await saveManual(100);
    await _showCard(tester);
    expect(find.text('剩余 99.5 GB'), findsOneWidget);
    await _tap(tester, 'edit');
    expect(_value(tester, 'remaining'), '99.5');
    await _tap(tester, 'save');
    expect((await MobileDataPlan.load())!.remainingGb, 100);
    expect(find.text('剩余 99.5 GB'), findsOneWidget);

    await _tap(tester, 'edit');
    await tester.enterText(_key('remaining'), '');
    await tester.pumpAndSettle();
    expect(find.text('自动计算'), findsOneWidget);
    await _tap(tester, 'save');
    expect(find.text('剩余 120 GB'), findsOneWidget);
    expect(calls.last.arguments, isNull);
    expect((await MobileDataPlan.load())!.fromMonthStart, isTrue);
  });

  testWidgets('按月计算时自动扣除新增流量，进入后台后暂停统计', (tester) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await _showCard(tester);
    await _tap(tester, 'edit');
    await tester.enterText(_key('total'), '100');
    await _tap(tester, 'save');
    expect(find.text('剩余 85 GB'), findsOneWidget);
    todayRxMb += 256;
    await tester.pump(const Duration(minutes: 5));
    await tester.pumpAndSettle();
    expect(find.text('剩余 84.75 GB'), findsOneWidget);
    expect(calls, hasLength(2));

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump(const Duration(minutes: 6));
    expect(calls, hasLength(2));
    todayRxMb += 768;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('剩余 84 GB'), findsOneWidget);
    expect((await MobileDataPlan.load())!.totalGb, 100);
  });

  testWidgets('未获得统计权限不将总量当成余额，授权后卡片自动更新', (tester) async {
    usageError = 'permission_denied';
    await _showCard(tester);
    await _tap(tester, 'edit');
    await tester.enterText(_key('total'), '100');
    await _tap(tester, 'save');
    expect(find.text('授权查看余量'), findsOneWidget);
    expect(find.text('剩余 100 GB'), findsNothing);
    expect(actions, isEmpty);
    await _tap(tester, 'details');
    await tester.tap(grant);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    usageError = null;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('本月已用 15 GB'), findsOneWidget);
    Navigator.pop(tester.element(selectedUsage));
    await tester.pumpAndSettle();
    expect(find.text('剩余 85 GB'), findsOneWidget);
  });

  testWidgets('使用情况未授权时按需跳转设置，恢复前台后自动重读用量', (tester) async {
    usageError = 'permission_denied';
    await _showCard(tester);
    await _tap(tester, 'details');
    expect(grant, findsOneWidget);
    expect(selectedUsage, findsNothing);
    expect(calls.single.method, 'getDailyMobileUsage');
    await tester.tap(grant);
    await tester.pumpAndSettle();
    expect(calls.last.method, 'openUsageAccessSettings');

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    usageError = null;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(grant, findsNothing);
    expect(calls.last.method, 'getDailyMobileUsage');
    expect(tester.widget<Text>(selectedUsage).data, '1.5 GB');
  });

  testWidgets('每日用量查询失败时可以重试，不把读取错误显示成零流量', (tester) async {
    usageError = 'read_failed';
    await _showCard(tester);
    await _tap(tester, 'details');
    expect(selectedUsage, findsNothing);
    expect(grant, findsNothing);
    usageError = null;
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(retry, findsNothing);
    expect(tester.widget<Text>(selectedUsage).data, '1.5 GB');
    expect(calls.map((call) => call.method), [
      'getDailyMobileUsage',
      'getDailyMobileUsage',
    ]);
  });

  testWidgets('月初只有今天时不补入上月日期', (tester) async {
    messenger.setMockMethodCallHandler(PhoneSmsService.channel, (call) async {
      expect(call.method, 'getDailyMobileUsage');
      return [
        {'date': '2027-01-01', 'rxBytes': 0, 'txBytes': 0},
      ];
    });
    await _showCard(tester);
    await _tap(tester, 'details');
    expect(find.byKey(const ValueKey('usage-timeline')), findsNothing);
    expect(find.text('2027-01-01'), findsOneWidget);
    expect(find.text('今天'), findsOneWidget);
    expect(tester.widget<Text>(selectedUsage).data, '0 B');
    expect(tester.takeException(), isNull);
  });

  testWidgets('月初几天均无移动流量时显示零用量，仍能选择日期', (tester) async {
    messenger.setMockMethodCallHandler(PhoneSmsService.channel, (call) async {
      expect(call.method, 'getDailyMobileUsage');
      return [
        for (int day = 1; day <= 5; day++)
          {'date': '2026-12-0$day', 'rxBytes': 0, 'txBytes': 0},
      ];
    });
    await _showCard(tester);
    await _tap(tester, 'details');
    expect(tester.widget<Text>(selectedUsage).data, '0 B');
    await tester.tap(find.byKey(const ValueKey('usage-day-2026-12-04')));
    await tester.pumpAndSettle();
    expect(find.text('2026-12-04'), findsOneWidget);
    expect(tester.widget<Text>(selectedUsage).data, '0 B');
    expect(tester.takeException(), isNull);
  });

  testWidgets('窄屏左侧可设置流量，右侧保留元旦倒计时，手动保存与清除无需短信权限', (tester) async {
    usageError = 'permission_denied';
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await _showCard(tester);
    final countdown = find.text('距元旦还有 4 天');
    expect(find.text('设置流量'), findsOneWidget);
    expect(
      tester.getCenter(_key('edit')).dx,
      lessThan(tester.getCenter(countdown).dx),
    );
    await _tap(tester, 'edit');
    await tester.enterText(_key('total'), '100');
    await tester.enterText(_key('remaining'), '120');
    await _tap(tester, 'save');
    expect(_key('total'), findsOneWidget);
    expect(await MobileDataPlan.load(), isNull);
    await tester.enterText(_key('remaining'), '72.5');
    await _tap(tester, 'save');
    final saved = (await MobileDataPlan.load())!;
    expect(saved.totalGb, 100);
    expect(saved.remainingGb, 72.5);
    expect(saved.fromMonthStart, isFalse);

    await tester.pumpWidget(const SizedBox.shrink());
    await _showCard(tester);
    expect(find.text('剩余 72.5 GB'), findsOneWidget);
    await _tap(tester, 'edit');
    for (final removed in [
      '短信自动更新',
      '从短信获取',
      '按本月用量计算',
      '手动填写套餐用量',
      '已用 27.5 GB',
      '手动填写 ·',
      '开启后，收到',
      '手动读取最近的流量提醒',
    ]) {
      expect(find.textContaining(removed), findsNothing);
    }
    await tester.enterText(_key('remaining'), '12');
    await _tap(tester, 'cancel');
    expect((await MobileDataPlan.load())?.remainingGb, 72.5);
    await _tap(tester, 'edit');
    await _tap(tester, 'clear');
    expect(await MobileDataPlan.load(), isNull);
    expect(find.text('设置流量'), findsOneWidget);
    expect(actions, isEmpty);
    expect(tester.takeException(), isNull);
  });
}
