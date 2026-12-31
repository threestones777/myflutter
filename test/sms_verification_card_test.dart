import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intaroado/pages/sms_thread.dart';
import 'package:intaroado/services/app_theme.dart';
import 'package:intaroado/services/phone_sms_service.dart';
import 'package:material_ui/material_ui.dart';

import 'localized_app.dart';

void main() {
  const sender = '10600001';
  const body = '【示例服务】验证码：001705，仅用于测试，请勿转发。';
  final copied = <String>[];

  Map<String, Object> message(int id, String text, {bool sent = false}) => {
    'id': id,
    'address': sender,
    'date': DateTime(2026, 1, 1, 10, id).millisecondsSinceEpoch,
    'type': sent ? SmsMessage.typeSent : SmsMessage.typeInbox,
    'body': text,
  };

  Future<void> openThread(
    WidgetTester tester,
    List<Map<String, Object>> messages, {
    AppPalette palette = AppPalettes.breakfast,
    double width = 390,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 900);
    addTearDown(tester.view.reset);
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(PhoneSmsService.channel, (call) async {
      if (call.method == 'getThread') return messages;
      return null;
    });
    copied.clear();
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied.add((call.arguments as Map)['text'] as String);
      }
      return null;
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(PhoneSmsService.channel, null);
      messenger.setMockMethodCallHandler(SystemChannels.platform, null);
    });
    await tester.pumpWidget(
      localizedApp(
        const SmsThreadPage(address: sender, threadId: 1),
        theme: buildAppTheme(palette),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('验证码卡片只在用户点击复制时写入验证码，保留前导零', (tester) async {
    await openThread(tester, [message(1, body)]);
    expect(find.text('验证消息'), findsOneWidget);
    expect(find.text('验证码'), findsOneWidget);
    expect(find.text('001705'), findsOneWidget);
    expect(copied, isEmpty);

    await tester.tap(find.text('复制验证码'));
    await tester.pumpAndSettle();
    expect(copied, ['001705']);
    expect(find.text('验证码已复制'), findsOneWidget);
  });

  testWidgets('切换原文只影响当前短信，可切回卡片', (tester) async {
    await openThread(tester, [
      message(1, body),
      message(2, '【测试平台】8321 为您的登录验证码。'),
    ]);
    expect(find.text('复制验证码'), findsNWidgets(2));
    await tester.tap(find.text('显示原文').first);
    await tester.pumpAndSettle();
    expect(find.text(body), findsOneWidget);
    expect(find.text('001705'), findsNothing);
    expect(find.text('8321'), findsOneWidget);
    expect(find.text('复制验证码'), findsOneWidget);

    await tester.tap(find.text('显示卡片'));
    await tester.pumpAndSettle();
    expect(find.text('001705'), findsOneWidget);
    expect(find.text('显示原文'), findsNWidgets(2));
    expect(copied, isEmpty);
  });

  testWidgets('普通数字、发出的短信和多个不同验证码不生成单码卡片', (tester) async {
    const ordinary = '【测试平台】订单 882266 已完成。';
    const multiple = '登录验证码：2345，支付验证码：6789。';
    await openThread(tester, [
      message(1, ordinary),
      message(2, body, sent: true),
      message(3, multiple),
    ]);
    for (final text in [ordinary, body, multiple]) {
      expect(find.text(text), findsOneWidget);
    }
    expect(find.text('复制验证码'), findsNothing);
    expect(find.text('显示原文'), findsNothing);
    expect(copied, isEmpty);
  });

  testWidgets('窄屏大字夜间主题下长按卡片仍可复制整条短信或删除', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    const text = '【测试平台】验证码为 01020304，5 分钟内有效。';
    await openThread(
      tester,
      [message(1, text)],
      palette: AppPalettes.starry,
      width: 320,
    );
    expect(find.text('01020304'), findsOneWidget);
    await tester.longPress(find.text('验证消息'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('message-action-delete')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('message-action-copy')));
    await tester.pumpAndSettle();
    expect(copied, [text]);
    expect(tester.takeException(), isNull);
  });
}
