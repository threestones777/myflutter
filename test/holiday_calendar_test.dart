import 'package:flutter_test/flutter_test.dart';
import 'package:intaroado/services/holiday_calendar.dart';

void main() {
  test('完整历表范围内每年都有七个节日，按起始日期排序', () {
    for (var year = firstHolidayYear; year <= lastHolidayYear; year++) {
      final periods = holidaysForYear(year);
      expect(
        periods.expand((p) => p.holidays),
        unorderedEquals(StatutoryHoliday.values),
        reason: '$year',
      );
      expect(
        periods.map((p) => p.start),
        orderedEquals(periods.map((p) => p.start).toList()..sort()),
        reason: '$year',
      );
    }
  });

  test('2008–2027 年通知覆盖全部假期，补班均在周末且不与任何假期重合', () {
    final breaks = <DateTime>{};
    final workdays = <DateTime>{};
    final combinedYears = <int>[];
    for (var year = 2008; year <= 2027; year++) {
      for (final period in holidaysForYear(year)) {
        if (period.combined) combinedYears.add(year);
        expect(period.end.year, year);
        expect(period.length, greaterThan(0));
        for (var i = 0; i < period.length; i++) {
          final date = period.start.add(Duration(days: i));
          expect(breaks.add(date), isTrue, reason: '重复放假 $date');
        }
        expect(period.makeupDays, isNotNull, reason: '$year ${period.holiday}');
        for (final date in period.makeupDays!) {
          expect(
            date.weekday,
            greaterThanOrEqualTo(DateTime.saturday),
            reason: '$date',
          );
          expect(workdays.add(date), isTrue, reason: '重复补班 $date');
        }
      }
    }
    expect(breaks.intersection(workdays), isEmpty);
    expect(combinedYears, [2009, 2012, 2017, 2020, 2023, 2025]);
  });

  // 以通知中的首日和天数校验结束日，覆盖跨月连休。
  void verify(
    StatutoryHoliday holiday,
    String start,
    int days, [
    List<String> makeup = const [],
  ]) {
    DateTime date(String day) => DateTime.parse('${day}T00:00:00Z');
    final first = date(start);
    final period = holidaysForYear(first.year)
        .singleWhere((p) => p.holiday == holiday);
    expect(period.start, first);
    expect(period.end, first.add(Duration(days: days - 1)));
    expect(period.length, days);
    expect(period.makeupDays, makeup.map(date).toList(), reason: start);
  }

  test('2025 年正式安排，国庆和中秋合并放假', () {
    verify(StatutoryHoliday.newYear, '2025-01-01', 1);
    verify(StatutoryHoliday.springFestival, '2025-01-28', 8, [
      '2025-01-26',
      '2025-02-08',
    ]);
    verify(StatutoryHoliday.qingming, '2025-04-04', 3);
    verify(StatutoryHoliday.labourDay, '2025-05-01', 5, ['2025-04-27']);
    verify(StatutoryHoliday.dragonBoat, '2025-05-31', 3);
    verify(StatutoryHoliday.midAutumn, '2025-10-01', 8, [
      '2025-09-28',
      '2025-10-11',
    ]);
  });

  test('2026 年正式安排，国庆补班有一天在中秋之前', () {
    verify(StatutoryHoliday.newYear, '2026-01-01', 3, ['2026-01-04']);
    verify(StatutoryHoliday.springFestival, '2026-02-15', 9, [
      '2026-02-14',
      '2026-02-28',
    ]);
    verify(StatutoryHoliday.qingming, '2026-04-04', 3);
    verify(StatutoryHoliday.labourDay, '2026-05-01', 5, ['2026-05-09']);
    verify(StatutoryHoliday.dragonBoat, '2026-06-19', 3);
    verify(StatutoryHoliday.midAutumn, '2026-09-25', 3);
    verify(StatutoryHoliday.nationalDay, '2026-10-01', 7, [
      '2026-09-20',
      '2026-10-10',
    ]);
  });

  test('2027 年正式安排，端午和中秋只放一天且无需补班', () {
    verify(StatutoryHoliday.newYear, '2027-01-01', 3);
    verify(StatutoryHoliday.springFestival, '2027-02-05', 9, [
      '2027-01-31',
      '2027-02-14',
    ]);
    verify(StatutoryHoliday.qingming, '2027-04-03', 3);
    verify(StatutoryHoliday.labourDay, '2027-05-01', 5, ['2027-05-08']);
    verify(StatutoryHoliday.dragonBoat, '2027-06-09', 1);
    verify(StatutoryHoliday.midAutumn, '2027-09-15', 1);
    verify(StatutoryHoliday.nationalDay, '2027-10-01', 7, [
      '2027-09-26',
      '2027-10-09',
    ]);
  });

  test('未收录年份保留节日推算，补班未知和已确认无补班可区分', () {
    for (final year in [firstHolidayYear, 2007, 2028, 2031, lastHolidayYear]) {
      expect(
        holidaysForYear(year).map((p) => p.makeupDays),
        everyElement(isNull),
      );
    }
    final early = holidaysForYear(2007);
    expect(early[1].start, DateTime.utc(2007, 2, 18));
    expect(early[1].length, 3);
    expect(early[3].length, 1);
    final future = holidaysForYear(2028);
    expect(future[1].start, DateTime.utc(2028, 1, 25));
    expect(future[1].length, 4);
    expect(future[3].length, 2);
    expect(holidaysForYear(2027).first.makeupDays, isEmpty);
  });

  test('倒计时以今天为准，支持跨年份，假期结束后按结束日计算', () {
    final periods = holidaysForYear(2027);
    expect(periods.first.daysFrom(DateTime(2026, 12, 29, 23, 59)), 3);
    expect(periods.first.daysFrom(DateTime(2027, 1, 2)), 0);
    expect(periods.first.daysFrom(DateTime(2027, 1, 4)), -1);
    final spring = periods[1];
    expect(spring.start, DateTime.utc(2027, 2, 5));
    expect(spring.end, DateTime.utc(2027, 2, 13));
    expect(spring.daysFrom(DateTime(2027, 2, 4, 23, 59)), 1);
    expect(spring.daysFrom(DateTime(2027, 2, 5)), 0);
    expect(spring.daysFrom(DateTime(2027, 2, 13, 23, 59)), 0);
    expect(spring.daysFrom(DateTime(2027, 2, 15)), -2);
  });

  void check(String today, String target, int days, StatutoryHoliday holiday) {
    final result = holidayCountdownFor(DateTime.parse('${today}T23:59:59'));
    expect(result.date, DateTime.parse('${target}T00:00:00Z'), reason: today);
    expect(result.days, days, reason: today);
    expect(result.holidays, [holiday], reason: today);
  }

  test('跨年元旦从上一年十二月起算，补班保留实际年份', () {
    final result = holidayCountdownFor(DateTime(2018, 12, 29, 23, 59));
    expect(result.period.start, DateTime.utc(2018, 12, 30));
    expect(result.period.end, DateTime.utc(2019, 1, 1));
    expect(result.period.makeupDays, [DateTime.utc(2018, 12, 29)]);
    check('2018-12-29', '2018-12-30', 1, StatutoryHoliday.newYear);
    check('2018-12-30', '2018-12-30', 0, StatutoryHoliday.newYear);
    check('2018-12-31', '2018-12-31', 0, StatutoryHoliday.newYear);
    check('2019-01-01', '2019-01-01', 0, StatutoryHoliday.newYear);
    check('2019-01-02', '2019-02-04', 33, StatutoryHoliday.springFestival);
  });

  test('按自然日倒计时，跨年后元旦连休结束才切换到除夕', () {
    check('2026-12-31', '2027-01-01', 1, StatutoryHoliday.newYear);
    check('2027-01-01', '2027-01-01', 0, StatutoryHoliday.newYear);
    check('2027-01-03', '2027-01-03', 0, StatutoryHoliday.newYear);
    check('2027-01-04', '2027-02-05', 32, StatutoryHoliday.springFestival);
  });

  test('连休期间显示当天，结束后直接切换到下一节日', () {
    for (var day = 5; day <= 13; day++) {
      final date = '2027-02-${day.toString().padLeft(2, '0')}';
      check(date, date, 0, StatutoryHoliday.springFestival);
    }
    check('2027-02-14', '2027-04-03', 48, StatutoryHoliday.qingming);
    check('2027-04-06', '2027-05-01', 25, StatutoryHoliday.labourDay);
    check('2027-05-02', '2027-05-02', 0, StatutoryHoliday.labourDay);
    check('2027-05-06', '2027-06-09', 34, StatutoryHoliday.dragonBoat);
    check('2027-06-10', '2027-09-15', 97, StatutoryHoliday.midAutumn);
    check('2027-09-16', '2027-10-01', 15, StatutoryHoliday.nationalDay);
    check('2027-10-07', '2027-10-07', 0, StatutoryHoliday.nationalDay);
    check('2027-10-08', '2028-01-01', 85, StatutoryHoliday.newYear);
    expect(
      holidayCountdownFor(DateTime(2027, 10, 8)).period.makeupDays,
      isNull,
    );
  });

  test('中秋国庆正式合并时只算一次连休，倒计时保留两个节名', () {
    expect(holidaysForYear(2025), hasLength(6));
    for (var day = 0; day <= 8; day++) {
      final result = holidayCountdownFor(DateTime(2025, 10, day));
      expect(result.period.combined, isTrue);
      expect(result.holidays, [
        StatutoryHoliday.midAutumn,
        StatutoryHoliday.nationalDay,
      ]);
      expect(result.days, day == 0 ? 1 : 0);
      expect(result.date, DateTime.utc(2025, 10, day == 0 ? 1 : day));
    }
    check('2025-10-09', '2026-01-01', 84, StatutoryHoliday.newYear);
  });

  test('无调休安排且中秋晚于国庆时按公历日期排序', () {
    check('2044-09-30', '2044-10-01', 1, StatutoryHoliday.nationalDay);
    check('2044-10-04', '2044-10-05', 1, StatutoryHoliday.midAutumn);
    check('2044-10-06', '2045-01-01', 87, StatutoryHoliday.newYear);
  });

  test('闰五月初五不重复计算端午节', () {
    check('2028-05-28', '2028-05-28', 0, StatutoryHoliday.dragonBoat);
    check('2028-06-27', '2028-10-01', 96, StatutoryHoliday.nationalDay);
  });

  test('中秋与国庆同日时两者都显示，次日只保留国庆', () {
    final overlap = holidaysForYear(2031)
        .where((p) => p.start == DateTime.utc(2031, 10));
    expect(overlap.map((p) => p.holiday), [
      StatutoryHoliday.midAutumn,
      StatutoryHoliday.nationalDay,
    ]);
    expect(overlap.map((p) => p.end.day), [1, 3]);
    for (final days in [1, 0]) {
      final result = holidayCountdownFor(DateTime(2031, 10, 1 - days));
      expect(result.date, DateTime.utc(2031, 10, 1));
      expect(result.days, days);
      expect(
        result.holidays,
        unorderedEquals([
          StatutoryHoliday.midAutumn,
          StatutoryHoliday.nationalDay,
        ]),
      );
    }
    check('2031-10-02', '2031-10-02', 0, StatutoryHoliday.nationalDay);
  });

  test('超出农历数据范围仍可显示固定公历节日', () {
    check('2101-04-01', '2101-05-01', 30, StatutoryHoliday.labourDay);
    check('2101-12-31', '2102-01-01', 1, StatutoryHoliday.newYear);
  });
}
