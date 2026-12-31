import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:intaroado/services/mobile_data_plan.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final received = DateTime(2026, 12, 28, 14, 57);
  final plan = MobileDataPlan(
    totalGb: 135,
    remainingGb: 92.837,
    updatedAt: received,
  );
  const gb = 1024 * 1024 * 1024;
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('兼容旧版手动余额和时间格式，忽略未知来源与异常值', () async {
    final raw = {
      'totalGb': 135,
      'remainingGb': 92.837,
      'carrier': null,
      'updatedAt': received.toIso8601String(),
    };
    SharedPreferences.setMockInitialValues({
      'mobile_data_plan_v1': jsonEncode(raw),
    });
    expect((await MobileDataPlan.load())?.updatedAt, received);
    final parsed = MobileDataPlan.fromMap({
      ...raw,
      'updatedAt': received.millisecondsSinceEpoch,
    })!;
    expect(parsed.updatedAt, received);
    expect(parsed.fromMonthStart, isFalse);
    expect(parsed.totalGb, 135);
    expect(parsed.usedGb, closeTo(42.163, 1e-9));
    expect((parsed.fraction * 100).round(), 69);
    expect(MobileDataPlan.fromMap({...raw, 'carrier': '10016'}), isNull);
    expect(MobileDataPlan.fromMap({...raw, 'updatedAt': -1}), isNull);
    expect(MobileDataPlan.fromMap({...raw, 'remainingGb': 140}), isNull);
  });

  test('只设总量时保存按月计算模式，累计本月每天的下载和上传', () async {
    await MobileDataPlan(
      totalGb: 10,
      remainingGb: 10,
      updatedAt: DateTime(2026, 12, 2, 12),
      fromMonthStart: true,
    ).save();
    final saved = (await MobileDataPlan.load())!;
    expect(saved.fromMonthStart, isTrue);
    final days = [
      MobileUsageDay('2026-12-01', gb, gb ~/ 4),
      MobileUsageDay('2026-12-02', gb ~/ 2, gb ~/ 4),
    ];
    expect(saved.estimateRemainingGb(days), 8);
    expect((await MobileDataPlan.load())!.remainingGb, 10);
  });

  test('手动校准只扣当日新增与后续用量，反复刷新不重复扣减', () {
    final days = [
      MobileUsageDay('2026-12-27', gb, gb),
      MobileUsageDay.fromPlatform({
        'date': '2026-12-28',
        'rxBytes': 2 * gb,
        'txBytes': gb ~/ 2,
        'afterBytes': gb ~/ 4,
      }),
      MobileUsageDay('2026-12-29', gb ~/ 2, gb ~/ 4),
    ];
    expect(days[1].totalBytes, 5 * gb ~/ 2);
    final estimate = plan.estimateRemainingGb(days);
    expect(estimate, closeTo(91.837, 1e-9));
    expect(plan.estimateRemainingGb(days), estimate);
    expect(plan.remainingGb, 92.837);
  });

  test('旧短信快照仅迁移总量，清除自动更新标志和短信校准时间', () async {
    const key = 'mobile_data_plan_v1';
    for (final carrier in ['10010', '10000', '10086']) {
      SharedPreferences.setMockInitialValues({
        'mobile_data_auto_v1': true,
        key: jsonEncode({
          'totalGb': 135,
          'remainingGb': 92.837,
          'carrier': carrier,
          'updatedAt': received.millisecondsSinceEpoch,
          'usageAsOf': DateTime(2026, 12, 28).millisecondsSinceEpoch,
        }),
      });
      final saved = (await MobileDataPlan.load())!;
      expect(saved.totalGb, 135);
      expect(saved.remainingGb, 135);
      expect(saved.fromMonthStart, isTrue);
      expect(saved.calibratedAt, isNull);
      expect(
        saved.estimateRemainingGb([
          MobileUsageDay('2026-12-01', gb, 0),
          MobileUsageDay('2026-12-28', gb, gb ~/ 2, afterBytes: 0),
        ]),
        132.5,
      );
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.containsKey('mobile_data_auto_v1'), isFalse);
      final migrated = jsonDecode(prefs.getString(key)!) as Map;
      expect(migrated.containsKey('carrier'), isFalse);
      expect(migrated.containsKey('usageAsOf'), isFalse);
      expect(migrated['fromMonthStart'], isTrue);
      expect((await MobileDataPlan.load())!.calibratedAt, isNull);
    }
  });

  test('仅存在旧自动更新开关时不生成套餐', () async {
    SharedPreferences.setMockInitialValues({'mobile_data_auto_v1': true});
    expect(await MobileDataPlan.load(), isNull);
    expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
  });

  test('旧版统计缺少分段用量时跳过校准当天，仍扣除后续整天', () {
    final days = [
      MobileUsageDay('2026-12-28', gb, gb),
      MobileUsageDay('2026-12-29', gb, 0),
    ];
    expect(plan.estimateRemainingGb(days), closeTo(91.837, 1e-9));
  });

  test('手填余量耗尽后显示零，次月从总量重新扣减', () {
    final manual = MobileDataPlan(
      totalGb: 10,
      remainingGb: 1,
      updatedAt: DateTime(2026, 12, 1, 10),
    );
    final days = [MobileUsageDay('2026-12-01', gb, gb, afterBytes: gb ~/ 4)];
    expect(manual.estimateRemainingGb(days), 0.75);
    days.add(MobileUsageDay('2026-12-02', gb, 0));
    expect(manual.estimateRemainingGb(days), 0);
    final nextMonth = [MobileUsageDay('2027-01-01', 0, gb)];
    expect(manual.estimateRemainingGb(nextMonth), 9);
  });

  test('校准后用量必须是非负整数且不能高于全天用量', () {
    for (final invalid in [-1, 301, '100']) {
      expect(
        () => MobileUsageDay.fromPlatform({
          'date': '2026-12-28',
          'rxBytes': 200,
          'txBytes': 100,
          'afterBytes': invalid,
        }),
        throwsFormatException,
      );
    }
  });

  test('手动输入须为有效非负数，剩余流量不超过总量', () {
    expect(MobileDataPlan.isValid(135, 0), isTrue);
    expect(MobileDataPlan.isValid(135, 135), isTrue);
    for (final value in [-1.0, double.nan, double.infinity]) {
      expect(MobileDataPlan.isValid(135, value), isFalse);
      expect(MobileDataPlan.isValid(value, 0), isFalse);
    }
    expect(MobileDataPlan.isValid(0, 0), isFalse);
    expect(MobileDataPlan.isValid(100, 101), isFalse);
    expect(MobileDataPlan.formatGb(0), '0');
    expect(MobileDataPlan.formatGb(100), '100');
    expect(MobileDataPlan.formatGb(1.20), '1.2');
    expect(MobileDataPlan.formatGb(92.8371), '92.837');
  });

  test('手动设置可覆盖，清除后无记录', () async {
    expect(await MobileDataPlan.load(), isNull);
    await plan.save();
    final prefs = await SharedPreferences.getInstance();
    final key = prefs.getKeys().single;
    expect(prefs.getString(key), isNot(contains('carrier')));
    final saved = (await MobileDataPlan.load())!;
    expect(saved.totalGb, 135);
    expect(saved.remainingGb, 92.837);
    expect(saved.updatedAt, received);
    expect(saved.calibratedAt, received);
    await MobileDataPlan(
      totalGb: 10,
      remainingGb: 10,
      updatedAt: received,
    ).save();
    final manual = (await MobileDataPlan.load())!;
    expect(manual.fraction, 1);
    expect(manual.fromMonthStart, isFalse);
    await MobileDataPlan.clear();
    expect(await MobileDataPlan.load(), isNull);
    expect(prefs.getKeys(), isEmpty);
    await prefs.setString(key, 'corrupt');
    expect(await MobileDataPlan.load(), isNull);
  });
}
