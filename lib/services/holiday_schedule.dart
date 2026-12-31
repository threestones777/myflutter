part of 'holiday_calendar.dart';

// 按通知录入完整的公历日期（YYYYMMDD），避免跨年元旦及其补班归错年份。
// 新增年份时填写实际连休的首尾两天及全部补班日。未收录年份沿用节日推算。
class _Break {
  const _Break(this.holiday, this.start, this.end, [this.makeup = const []])
    : combined = false;

  const _Break.combined(this.start, this.end, this.makeup)
    : holiday = StatutoryHoliday.midAutumn,
      combined = true;

  final StatutoryHoliday holiday;
  final bool combined;
  final int start;
  final int end;
  final List<int> makeup;

  static DateTime _date(int value) =>
      DateTime.utc(value ~/ 10000, value ~/ 100 % 100, value % 100);

  HolidayPeriod toPeriod() => HolidayPeriod._(
    holiday,
    _date(start),
    _date(end),
    combined: combined,
    makeupDays: List.unmodifiable(makeup.map(_date)),
  );
}

const _schedules = <int, List<_Break>>{
  ..._earlySchedules,
  ..._pastSchedules,
  // 国办发明电〔2024〕12号
  // https://www.forestry.gov.cn/c/www/szxx/594663.jhtml
  2025: [
    _Break(StatutoryHoliday.newYear, 20250101, 20250101),
    _Break(StatutoryHoliday.springFestival, 20250128, 20250204, [
      20250126,
      20250208,
    ]),
    _Break(StatutoryHoliday.qingming, 20250404, 20250406),
    _Break(StatutoryHoliday.labourDay, 20250501, 20250505, [20250427]),
    _Break(StatutoryHoliday.dragonBoat, 20250531, 20250602),
    _Break.combined(20251001, 20251008, [20250928, 20251011]),
  ],
  // 国办发明电〔2025〕7号
  // https://www.beijing.gov.cn/zhengce/zhengcefagui/202511/t20251104_4258873.html
  2026: [
    _Break(StatutoryHoliday.newYear, 20260101, 20260103, [20260104]),
    _Break(StatutoryHoliday.springFestival, 20260215, 20260223, [
      20260214,
      20260228,
    ]),
    _Break(StatutoryHoliday.qingming, 20260404, 20260406),
    _Break(StatutoryHoliday.labourDay, 20260501, 20260505, [20260509]),
    _Break(StatutoryHoliday.dragonBoat, 20260619, 20260621),
    _Break(StatutoryHoliday.midAutumn, 20260925, 20260927),
    _Break(StatutoryHoliday.nationalDay, 20261001, 20261007, [
      20260920,
      20261010,
    ]),
  ],
  // 国办发明电〔2026〕10号
  // https://gaj.wuhan.gov.cn/jmzx/gwyxx/202611/t20261106_2875651.html
  2027: [
    _Break(StatutoryHoliday.newYear, 20270101, 20270103),
    _Break(StatutoryHoliday.springFestival, 20270205, 20270213, [
      20270131,
      20270214,
    ]),
    _Break(StatutoryHoliday.qingming, 20270403, 20270405),
    _Break(StatutoryHoliday.labourDay, 20270501, 20270505, [20270508]),
    _Break(StatutoryHoliday.dragonBoat, 20270609, 20270609),
    _Break(StatutoryHoliday.midAutumn, 20270915, 20270915),
    _Break(StatutoryHoliday.nationalDay, 20271001, 20271007, [
      20270926,
      20271009,
    ]),
  ],
};
