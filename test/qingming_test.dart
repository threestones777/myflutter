import 'package:flutter_test/flutter_test.dart';
import 'package:intaroado/services/qingming.dart';

void main() {
  test('清明随节气日期变化，涵盖四年周期的分界和世纪平年', () {
    const expected = {
      1900: 5,
      1910: 6,
      1914: 5,
      1943: 6,
      1947: 5,
      1976: 4,
      2005: 5,
      2009: 4,
      2026: 5,
      2027: 5,
      2028: 4,
      2029: 4,
      2038: 5,
      2042: 4,
      2071: 5,
      2075: 4,
      2099: 4,
      2100: 5,
    };
    expected.forEach((year, day) {
      expect(qingmingDay(year), day, reason: '$year 年');
    });
  });

  test('不向历表范围外推算', () {
    expect(() => qingmingDay(1899), throwsRangeError);
    expect(() => qingmingDay(2101), throwsRangeError);
  });
}
