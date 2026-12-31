/// 1900–2100 年清明节气在北京时间对应的公历 4 月日号。
/// 四年周期分段见《节气与太阳的关系》，边界年参照香港天文台历表。
/// https://www.cwa.gov.tw/Data/knowledge/announce/astronomy3.pdf
/// https://www.hko.gov.hk/tc/gts/time/calendar/pdf/files/2100.pdf
int qingmingDay(int year) {
  RangeError.checkValueInInterval(year, 1900, 2100, 'year');
  final cycle = year % 4;
  return switch (year) {
    < 1912 => cycle < 2 ? 5 : 6,
    < 1944 => cycle < 3 ? 5 : 6,
    < 1976 => 5,
    < 2008 => cycle == 0 ? 4 : 5,
    < 2040 => cycle < 2 ? 4 : 5,
    < 2072 => cycle < 3 ? 4 : 5,
    < 2100 => 4,
    _ => 5, // 2100 年是平年。
  };
}
