import 'lunar_calendar.dart';
import 'qingming.dart';

part 'holiday_early_years.dart';
part 'holiday_history.dart';
part 'holiday_schedule.dart';

const int firstHolidayYear = 1900;
const int lastHolidayYear = 2100;

enum StatutoryHoliday {
  newYear,
  springFestival,
  qingming,
  labourDay,
  dragonBoat,
  midAutumn,
  nationalDay,
}

class HolidayPeriod {
  const HolidayPeriod._(
    this.holiday,
    this.start,
    this.end, {
    this.combined = false,
    this.makeupDays,
  });

  final StatutoryHoliday holiday;
  final DateTime start;
  final DateTime end;
  final bool combined;

  /// null 表示没有调休数据，空列表表示已确认无需补班。
  final List<DateTime>? makeupDays;

  int get length => end.difference(start).inDays + 1;

  List<StatutoryHoliday> get holidays => [
    holiday,
    if (combined) StatutoryHoliday.nationalDay,
  ];

  /// 假期前按开始日倒数，假期内为零，假期后从结束日起算负数。
  int daysFrom(DateTime now) {
    final today = DateTime.utc(now.year, now.month, now.day);
    if (today.isBefore(start)) return start.difference(today).inDays;
    if (today.isAfter(end)) return end.difference(today).inDays;
    return 0;
  }
}

class HolidayCountdown {
  const HolidayCountdown(this.date, this.days, this.holidays, this.period);

  /// 用 UTC 零点表示日历日期，避免夏令时造成相邻两天相差不足 24 小时。
  final DateTime date;
  final int days;
  final List<StatutoryHoliday> holidays;
  final HolidayPeriod period;
}

/// 优先使用国务院办公厅公布的连休区间。没有年度通知时只计算节日日期。
List<HolidayPeriod> holidaysForYear(int year) {
  final schedule = _schedules[year];
  if (schedule != null) {
    return [for (final entry in schedule) entry.toPeriod()];
  }

  // https://app.www.gov.cn/govdata/gov/202411/12/521605/article.html
  final periods = <HolidayPeriod>[];
  void add(StatutoryHoliday holiday, DateTime? start, [int length = 1]) {
    if (start == null) return;
    final end = start.add(Duration(days: length - 1));
    periods.add(HolidayPeriod._(holiday, start, end));
  }

  add(StatutoryHoliday.newYear, DateTime.utc(year));
  final first = solarDateForLunar(year, 1, 1);
  if (year >= 2025) {
    add(
      StatutoryHoliday.springFestival,
      first?.subtract(const Duration(days: 1)),
      4,
    );
  } else {
    add(StatutoryHoliday.springFestival, first, 3);
  }
  if (year >= firstHolidayYear && year <= lastHolidayYear) {
    add(StatutoryHoliday.qingming, DateTime.utc(year, 4, qingmingDay(year)));
  }
  add(StatutoryHoliday.labourDay, DateTime.utc(year, 5), year >= 2025 ? 2 : 1);
  add(StatutoryHoliday.dragonBoat, solarDateForLunar(year, 5, 5));
  add(StatutoryHoliday.midAutumn, solarDateForLunar(year, 8, 15));
  add(StatutoryHoliday.nationalDay, DateTime.utc(year, 10), 3);

  // 中秋可能晚于国庆或与其重合，按实际日期排序并保留两个节日。
  periods.sort((a, b) {
    final order = a.start.compareTo(b.start);
    return order != 0 ? order : a.holiday.index.compareTo(b.holiday.index);
  });
  return periods;
}

HolidayCountdown holidayCountdownFor(DateTime now) {
  final today = DateTime.utc(now.year, now.month, now.day);
  final remaining = holidaysForYear(now.year)
      .where((period) => !period.end.isBefore(today));
  // 次年元旦可能从本年 12 月开始连休。
  final first = remaining.firstOrNull ?? holidaysForYear(now.year + 1).first;
  final days = first.daysFrom(today);
  final holidays = first.holidays;
  // 未收录调休时，中秋和国庆依然可能同日。
  for (final other in remaining.skip(1)) {
    if (other.daysFrom(today) != days) break;
    holidays.addAll(other.holidays);
  }
  return HolidayCountdown(
    today.add(Duration(days: days)),
    days,
    holidays,
    first,
  );
}
