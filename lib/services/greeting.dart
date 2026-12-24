import 'package:intaroado/l10n/app_localizations.dart';

const String userName = '王振磊';

/// 按小时返回问候语：<6 深夜、<11 早上、<14 中午、<18 下午，其余晚上。
String greetingForHour(
  int hour,
  AppLocalizations l10n, [
  String name = userName,
]) {
  if (hour < 6) return l10n.greetingLateNight;
  if (hour < 11) return l10n.greetingMorning(name);
  if (hour < 14) return l10n.greetingNoon(name);
  if (hour < 18) return l10n.greetingAfternoon(name);
  return l10n.greetingEvening(name);
}
