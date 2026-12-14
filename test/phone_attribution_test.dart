import 'package:flutter_test/flutter_test.dart';
import 'package:intaroado/services/phone_attribution.dart';

void main() {
  test('builds attribution labels', () {
    expect(
      const PhoneAttribution(
        province: '广东',
        city: '汕头',
        carrier: '移动',
      ).label,
      '广东 汕头 移动',
    );
    expect(
      const PhoneAttribution(
        province: '北京',
        city: '北京',
        carrier: '电信',
      ).label,
      '北京 电信',
    );
    expect(
      const PhoneAttribution(province: '', city: '', carrier: '联通').label,
      '联通',
    );
    expect(
      PhoneAttribution.fromMap({
        'province': '浙江',
        'city': '绍兴',
        'carrier': '电信',
      }).label,
      '浙江 绍兴 电信',
    );
  });
}
