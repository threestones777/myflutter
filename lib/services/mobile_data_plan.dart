import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// 套餐总量及可选的手动校准值。估算出的实时余量不回写到这里。
class MobileDataPlan {
  const MobileDataPlan({
    required this.totalGb,
    required this.remainingGb,
    required this.updatedAt,
    this.fromMonthStart = false,
  });

  final double totalGb;
  final double remainingGb;
  final DateTime updatedAt;
  final bool fromMonthStart;

  DateTime? get calibratedAt => fromMonthStart ? null : updatedAt;

  double get usedGb => totalGb - remainingGb;
  double get fraction => remainingGb / totalGb;

  /// 以 Android 返回的本地自然日为准，避免跨月后继续使用上月余额。
  double estimateRemainingGb(List<MobileUsageDay> days) {
    final today = DateTime.parse(days.last.date);
    final month = DateTime(today.year, today.month);
    final saved = calibratedAt?.toLocal();
    final calibrated = saved != null && !saved.isBefore(month);
    final baseline = calibrated ? remainingGb : totalGb;
    final start = calibrated
        ? DateTime(saved.year, saved.month, saved.day)
        : month;
    var bytes = 0;
    for (final day in days) {
      final date = DateTime.parse(day.date);
      if (date.isBefore(start)) continue;
      if (calibrated && date == start && saved.isAfter(start)) {
        // 旧版原生端缺少分段统计时，不重复扣除校准前的流量。
        bytes += day.afterBytes ?? 0;
      } else {
        bytes += day.totalBytes;
      }
    }
    return (baseline - bytes / (1 << 30)).clamp(0.0, totalGb).toDouble();
  }

  static bool isValid(double total, double remaining) =>
      total.isFinite &&
      remaining.isFinite &&
      total > 0 &&
      remaining >= 0 &&
      remaining <= total;

  static String formatGb(double value) => value == 0
      ? '0'
      : value.toStringAsFixed(3).replaceFirst(RegExp(r'\.?0+$'), '');

  static const _key = 'mobile_data_plan_v1';
  static const _legacyAutoKey = 'mobile_data_auto_v1';

  static Future<MobileDataPlan?> load() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.containsKey(_legacyAutoKey)) await prefs.remove(_legacyAutoKey);
    final raw = prefs.get(_key);
    if (raw is! String) return null;
    try {
      final map = jsonDecode(raw);
      if (map is! Map<String, dynamic>) return null;
      final plan = fromMap(map);
      if (plan != null && map['carrier'] != null) {
        await prefs.setString(_key, plan._encode());
      }
      return plan;
    } on FormatException {
      return null;
    }
  }

  static MobileDataPlan? fromMap(Map<String, Object?> map) {
    final total = map['totalGb'];
    final remaining = map['remainingGb'];
    final time = map['updatedAt'];
    final sender = map['carrier'];
    if (total is! num ||
        remaining is! num ||
        !isValid(total.toDouble(), remaining.toDouble())) {
      return null;
    }
    if (sender != null && !const {'10010', '10086', '10000'}.contains(sender)) {
      return null;
    }
    // 兼容旧版手动保存的 ISO 字符串。
    final updatedAt = switch (time) {
      int ms when ms >= 0 && ms <= 8640000000000000 =>
        DateTime.fromMillisecondsSinceEpoch(ms),
      String iso => DateTime.tryParse(iso),
      _ => null,
    };
    if (updatedAt == null) return null;
    // 旧版短信快照仅继承套餐总量，避免把短信余额与整月消耗叠加扣减。
    final monthly = sender != null || map['fromMonthStart'] == true;
    return MobileDataPlan(
      totalGb: total.toDouble(),
      remainingGb: monthly ? total.toDouble() : remaining.toDouble(),
      updatedAt: updatedAt,
      fromMonthStart: monthly,
    );
  }

  String _encode() => jsonEncode({
    'totalGb': totalGb,
    'remainingGb': fromMonthStart ? totalGb : remainingGb,
    'updatedAt': updatedAt.millisecondsSinceEpoch,
    if (fromMonthStart) 'fromMonthStart': true,
  });

  Future<void> save() async {
    if (!isValid(totalGb, remainingGb)) {
      throw ArgumentError('Invalid mobile data plan');
    }
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString(_key, _encode())) {
      throw StateError('Could not save mobile data plan');
    }
  }

  static Future<void> clear() async {
    if (!await (await SharedPreferences.getInstance()).remove(_key)) {
      throw StateError('Could not remove mobile data plan');
    }
  }
}

/// 每天的图表始终使用完整上下行，校准当日另提供校准后消耗的字节数。
class MobileUsageDay {
  const MobileUsageDay(
    this.date,
    this.rxBytes,
    this.txBytes, {
    this.afterBytes,
  });

  factory MobileUsageDay.fromPlatform(Object? row) {
    if (row case {'date': String date, 'rxBytes': int rx, 'txBytes': int tx}
        when date.length == 10 &&
            DateTime.tryParse(date) != null &&
            rx >= 0 &&
            tx >= 0) {
      final after = row['afterBytes'];
      if (after == null || (after is int && after >= 0 && after <= rx + tx)) {
        return MobileUsageDay(date, rx, tx, afterBytes: after as int?);
      }
    }
    throw const FormatException('Invalid daily usage');
  }

  final String date;
  final int rxBytes;
  final int txBytes;
  final int? afterBytes;
  int get totalBytes => rxBytes + txBytes;
}
