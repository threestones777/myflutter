class LunarDate {
  const LunarDate({
    required this.year,
    required this.month,
    required this.day,
    required this.isLeapMonth,
  });

  final int year;
  final int month;
  final int day;
  final bool isLeapMonth;

  @override
  bool operator ==(Object other) =>
      other is LunarDate &&
      other.year == year &&
      other.month == month &&
      other.day == day &&
      other.isLeapMonth == isLeapMonth;

  @override
  int get hashCode => Object.hash(year, month, day, isLeapMonth);
}

/// 农历 1900–2100 年数据：低 4 位为闰月（0 表示无闰月），
/// 0x10000 位为闰月大小（1 为大月 30 天），其余位依次表示正月至腊月大小。
const List<int> _lunarInfo = [
  0x04bd8,
  0x04ae0,
  0x0a570,
  0x054d5,
  0x0d260,
  0x0d950,
  0x16554,
  0x056a0,
  0x09ad0,
  0x055d2,
  0x04ae0,
  0x0a5b6,
  0x0a4d0,
  0x0d250,
  0x1d255,
  0x0b540,
  0x0d6a0,
  0x0ada2,
  0x095b0,
  0x14977,
  0x04970,
  0x0a4b0,
  0x0b4b5,
  0x06a50,
  0x06d40,
  0x1ab54,
  0x02b60,
  0x09570,
  0x052f2,
  0x04970,
  0x06566,
  0x0d4a0,
  0x0ea50,
  0x16a95,
  0x05ad0,
  0x02b60,
  0x186e3,
  0x092e0,
  0x1c8d7,
  0x0c950,
  0x0d4a0,
  0x1d8a6,
  0x0b550,
  0x056a0,
  0x1a5b4,
  0x025d0,
  0x092d0,
  0x0d2b2,
  0x0a950,
  0x0b557,
  0x06ca0,
  0x0b550,
  0x15355,
  0x04da0,
  0x0a5b0,
  0x14573,
  0x052b0,
  0x0a9a8,
  0x0e950,
  0x06aa0,
  0x0aea6,
  0x0ab50,
  0x04b60,
  0x0aae4,
  0x0a570,
  0x05260,
  0x0f263,
  0x0d950,
  0x05b57,
  0x056a0,
  0x096d0,
  0x04dd5,
  0x04ad0,
  0x0a4d0,
  0x0d4d4,
  0x0d250,
  0x0d558,
  0x0b540,
  0x0b6a0,
  0x195a6,
  0x095b0,
  0x049b0,
  0x0a974,
  0x0a4b0,
  0x0b27a,
  0x06a50,
  0x06d40,
  0x0af46,
  0x0ab60,
  0x09570,
  0x04af5,
  0x04970,
  0x064b0,
  0x074a3,
  0x0ea50,
  0x06b58,
  0x05ac0,
  0x0ab60,
  0x096d5,
  0x092e0,
  0x0c960,
  0x0d954,
  0x0d4a0,
  0x0da50,
  0x07552,
  0x056a0,
  0x0abb7,
  0x025d0,
  0x092d0,
  0x0cab5,
  0x0a950,
  0x0b4a0,
  0x0baa4,
  0x0ad50,
  0x055d9,
  0x04ba0,
  0x0a5b0,
  0x15176,
  0x052b0,
  0x0a930,
  0x07954,
  0x06aa0,
  0x0ad50,
  0x05b52,
  0x04b60,
  0x0a6e6,
  0x0a4e0,
  0x0d260,
  0x0ea65,
  0x0d530,
  0x05aa0,
  0x076a3,
  0x096d0,
  0x04afb,
  0x04ad0,
  0x0a4d0,
  0x1d0b6,
  0x0d250,
  0x0d520,
  0x0dd45,
  0x0b5a0,
  0x056d0,
  0x055b2,
  0x049b0,
  0x0a577,
  0x0a4b0,
  0x0aa50,
  0x1b255,
  0x06d20,
  0x0ada0,
  0x14b63,
  0x09370,
  0x049f8,
  0x04970,
  0x064b0,
  0x168a6,
  0x0ea50,
  0x06aa0,
  0x1a6c4,
  0x0aae0,
  0x092e0,
  0x0d2e3,
  0x0c960,
  0x0d557,
  0x0d4a0,
  0x0da50,
  0x05d55,
  0x056a0,
  0x0a6d0,
  0x055d4,
  0x052d0,
  0x0a9b8,
  0x0a950,
  0x0b4a0,
  0x0b6a6,
  0x0ad50,
  0x055a0,
  0x0aba4,
  0x0a5b0,
  0x052b0,
  0x0b273,
  0x06930,
  0x07337,
  0x06aa0,
  0x0ad50,
  0x14b55,
  0x04b60,
  0x0a570,
  0x054e4,
  0x0d160,
  0x0e968,
  0x0d520,
  0x0daa0,
  0x16aa6,
  0x056d0,
  0x04ae0,
  0x0a9d4,
  0x0a2d0,
  0x0d150,
  0x0f252,
  0x0d520, // 2100
];

int _leapMonth(int year) => _lunarInfo[year - 1900] & 0xf;

int _leapDays(int year) {
  if (_leapMonth(year) == 0) return 0;
  return (_lunarInfo[year - 1900] & 0x10000) != 0 ? 30 : 29;
}

int _monthDays(int year, int month) =>
    (_lunarInfo[year - 1900] & (0x10000 >> month)) != 0 ? 30 : 29;

int _yearDays(int year) {
  var sum = 348;
  final info = _lunarInfo[year - 1900];
  for (var bit = 0x8000; bit > 0x8; bit >>= 1) {
    if ((info & bit) != 0) sum += 1;
  }
  return sum + _leapDays(year);
}

final DateTime _lunarEpoch = DateTime.utc(1900, 1, 31);
final DateTime _lunarLastDay = DateTime.utc(2100, 12, 31);

/// 农历普通月的日期对应的公历日期。传统节日不在同名的闰月重复计算。
DateTime? solarDateForLunar(int year, int month, int day) {
  if (year < 1900 ||
      year > 2100 ||
      month < 1 ||
      month > 12 ||
      day < 1 ||
      day > _monthDays(year, month)) {
    return null;
  }
  var offset = day - 1;
  for (var y = 1900; y < year; y++) {
    offset += _yearDays(y);
  }
  final leap = _leapMonth(year);
  for (var m = 1; m < month; m++) {
    offset += _monthDays(year, m);
    if (m == leap) offset += _leapDays(year);
  }
  final solar = _lunarEpoch.add(Duration(days: offset));
  return solar.isAfter(_lunarLastDay) ? null : solar;
}

/// 将公历日期换算为农历日期，超出 1900-01-31 至 2100-12-31 范围时返回 null。
LunarDate? lunarDateFor(DateTime date) {
  final solar = DateTime.utc(date.year, date.month, date.day);
  if (solar.isBefore(_lunarEpoch) || solar.isAfter(_lunarLastDay)) return null;
  var offset = solar.difference(_lunarEpoch).inDays;

  var year = 1900;
  var days = 0;
  for (; year <= 2100 && offset > 0; year++) {
    days = _yearDays(year);
    offset -= days;
  }
  if (offset < 0) {
    offset += days;
    year--;
  }

  final leap = _leapMonth(year);
  var isLeap = false;
  var month = 1;
  for (; month < 13 && offset > 0; month++) {
    if (leap > 0 && month == leap + 1 && !isLeap) {
      month--;
      isLeap = true;
      days = _leapDays(year);
    } else {
      days = _monthDays(year, month);
    }
    if (isLeap && month == leap + 1) isLeap = false;
    offset -= days;
  }
  if (offset == 0 && leap > 0 && month == leap + 1) {
    if (isLeap) {
      isLeap = false;
    } else {
      isLeap = true;
      month--;
    }
  }
  if (offset < 0) {
    offset += days;
    month--;
  }
  return LunarDate(
    year: year,
    month: month,
    day: offset + 1,
    isLeapMonth: isLeap,
  );
}
