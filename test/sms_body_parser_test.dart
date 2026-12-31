import 'package:flutter_test/flutter_test.dart';
import 'package:intaroado/services/sms_body_parser.dart';

void main() {
  test('detects a link and keeps surrounding text', () {
    final segments = parseSmsBody(
      '如需查询流量使用详情请点击：https://u.10010.cn/uAapr 或拨打专线1001011查询。',
    );
    expect(segments.map((item) => item.kind), [
      SmsBodySegmentKind.text,
      SmsBodySegmentKind.link,
      SmsBodySegmentKind.text,
    ]);
    expect(segments[1].text, 'https://u.10010.cn/uAapr');
  });

  test('trims trailing punctuation from links', () {
    final segments = parseSmsBody('Visit https://example.com/x, thanks.');
    final link = segments.firstWhere(
      (item) => item.kind == SmsBodySegmentKind.link,
    );
    expect(link.text, 'https://example.com/x');
  });

  test('detects a code placed before the keyword', () {
    final segments = parseSmsBody(
      '【腾讯科技】 525839为您的登录验证码，请于5分钟内填写，如非本人操作，请忽略本短信。',
    );
    final code = segments.firstWhere(
      (item) => item.kind == SmsBodySegmentKind.code,
    );
    expect(code.text, '525839');
  });

  test('detects a code placed after the keyword', () {
    final segments = parseSmsBody('【中国农业银行】验证码015170，请不要告诉他人。');
    final code = segments.firstWhere(
      (item) => item.kind == SmsBodySegmentKind.code,
    );
    expect(code.text, '015170');
  });

  test('ignores numbers without a verification keyword', () {
    final segments = parseSmsBody(
      '截至12月13日24时，您当月套餐内国内通用流量已用21.775GB，剩余113.225GB。',
    );
    expect(
      segments.every((item) => item.kind == SmsBodySegmentKind.text),
      isTrue,
    );
  });

  test('验证码不会选到更近的手机尾号、订单号或链接中的数字', () {
    for (final text in [
      '您尾号1234，验证码为： 003912，请勿泄露。',
      '订单5678 的验证码是 003912，切勿转发验证码。',
      '登录验证码：003912，请查看 https://example.org/4321',
      'Your verification code is 003912. Do not share it.',
      '003912 is your OTP.',
    ]) {
      final segments = parseSmsBody(text);
      expect(segments.map((s) => s.text).join(), text);
      expect(
        segments
            .where((s) => s.kind == SmsBodySegmentKind.code)
            .map((s) => s.text),
        ['003912'],
        reason: text,
      );
    }
  });

  test('不把提醒中的服务电话或部分字母数字串当成数字验证码', () {
    for (final text in [
      '请勿告诉他人验证码，如有疑问请拨打10086。',
      '验证码：A12345Z',
      '访问 https://example.org/otp/012345 或致电 10086',
    ]) {
      expect(
        parseSmsBody(text).where((s) => s.kind == SmsBodySegmentKind.code),
        isEmpty,
        reason: text,
      );
    }
  });

  test('returns a single text segment for plain bodies', () {
    final segments = parseSmsBody('您的套餐余额为 10 元');
    expect(segments, hasLength(1));
    expect(segments.single.kind, SmsBodySegmentKind.text);
    expect(segments.single.text, '您的套餐余额为 10 元');
  });
}
