import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intaroado/pages/phone_sms.dart';
import 'package:intaroado/services/phone_sms_service.dart';
import 'package:material_ui/material_ui.dart';

import 'localized_app.dart';

void main() {
  final now = DateTime(2026, 12, 14, 10, 30).millisecondsSinceEpoch;

  late bool phoneDefault;
  late bool smsDefault;
  late bool callLogGranted;
  late bool smsGranted;
  late bool callGranted;
  late List<String> dialed;
  late List<Map<Object?, Object?>> sent;
  late List<int> readThreads;
  late List<String> permissionKinds;
  late List<int> deletedCalls;
  late List<int> deletedThreads;
  late Map<int, int> unread;
  String? pendingDial;

  final callLog = [
    {'id': 10, 'number': '13500135000', 'date': now, 'duration': 0, 'type': 2},
    {'id': 11, 'number': '10086', 'date': now, 'duration': 35, 'type': 1},
    {'id': 12, 'number': '95555', 'date': now - 3600000, 'duration': 0, 'type': 3},
  ];
  final conversations = [
    {
      'threadId': 1,
      'address': '10086',
      'snippet': '您的套餐余额为 10 元',
      'date': now,
    },
    {
      'threadId': 2,
      'address': '10690001',
      'snippet': '快递已到驿站',
      'date': now - 7200000,
    },
  ];
  final threads = {
    1: [
      {'address': '10086', 'body': '欢迎使用中国移动', 'date': now - 60000, 'type': 2},
      {'address': '10086', 'body': '您的套餐余额为 10 元', 'date': now, 'type': 1},
      {
        'address': '10086',
        'body': '您的验证码为 234567，请于5分钟内填写。详情 https://u.10010.cn/uAapr',
        'date': now - 30000,
        'type': 1,
      },
    ],
  };

  Map<String, Object?> state() => {
    'supported': true,
    'phoneDefault': phoneDefault,
    'smsDefault': smsDefault,
    'callLogGranted': callLogGranted,
    'callLogWriteGranted': true,
    'smsGranted': smsGranted,
    'callGranted': callGranted,
  };

  void installHandler() {
    phoneDefault = false;
    smsDefault = true;
    callLogGranted = true;
    smsGranted = true;
    callGranted = true;
    dialed = [];
    sent = [];
    readThreads = [];
    permissionKinds = [];
    deletedCalls = [];
    deletedThreads = [];
    unread = {1: 1, 2: 0};
    pendingDial = null;

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(PhoneSmsService.channel, (call) async {
          switch (call.method) {
            case 'getState':
              return state();
            case 'getCallLog':
              return callLogGranted ? callLog : <Object?>[];
            case 'getPhoneAttributions':
              final numbers = (call.arguments as List).cast<String>();
              return {
                for (final number in numbers)
                  if (number == '13500135000')
                    number: {
                      'province': '广东',
                      'city': '汕头',
                      'carrier': '移动',
                    },
              };
            case 'getConversations':
              return conversations
                  .map(
                    (item) => {
                      ...item,
                      'unread': unread[item['threadId'] as int] ?? 0,
                    },
                  )
                  .toList();
            case 'getThread':
              final args = Map<Object?, Object?>.from(call.arguments as Map);
              return threads[args['threadId']] ?? <Object?>[];
            case 'markThreadRead':
              final threadId = (call.arguments as num).toInt();
              readThreads.add(threadId);
              unread[threadId] = 0;
              return null;
            case 'deleteCallLogEntry':
              deletedCalls.add((call.arguments as num).toInt());
              return null;
            case 'deleteConversation':
              deletedThreads.add((call.arguments as num).toInt());
              return null;
            case 'sendSms':
              sent.add(Map<Object?, Object?>.from(call.arguments as Map));
              return null;
            case 'dial':
              dialed.add(call.arguments as String);
              return 'call';
            case 'requestPhoneRole':
              phoneDefault = true;
              return true;
            case 'requestSmsRole':
              smsDefault = true;
              return true;
            case 'requestPermissions':
              final kind = call.arguments as String;
              permissionKinds.add(kind);
              if (kind == 'callLog') callLogGranted = true;
              if (kind == 'sms') smsGranted = true;
              if (kind == 'call') callGranted = true;
              return state();
            case 'takePendingDialNumber':
              final value = pendingDial;
              pendingDial = null;
              return value;
            default:
              return null;
          }
        });
  }

  void resetHandler() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(PhoneSmsService.channel, null);
    PhoneSmsService.channel.setMethodCallHandler(null);
  }

  void sizeView(WidgetTester tester) {
    tester.view.physicalSize = const Size(1000, 2200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  testWidgets('shows recents, dials, and sends messages', (tester) async {
    installHandler();
    addTearDown(resetHandler);
    sizeView(tester);

    await tester.pumpWidget(localizedApp(const PhoneSmsPage()));
    await tester.pumpAndSettle();

    expect(find.text('未设为默认电话应用'), findsOneWidget);
    await tester.tap(find.text('设为默认电话应用'));
    await tester.pumpAndSettle();
    expect(phoneDefault, isTrue);
    expect(find.text('默认电话应用已授权'), findsNothing);
    expect(find.text('未设为默认电话应用'), findsNothing);

    expect(find.text('10086'), findsOneWidget);
    expect(find.text('95555'), findsOneWidget);
    expect(find.text('13500135000'), findsOneWidget);
    expect(find.textContaining('广东 汕头 移动'), findsOneWidget);
    expect(find.textContaining('未接'), findsWidgets);
    expect(find.textContaining('呼入'), findsWidgets);

    await tester.tap(find.byKey(const ValueKey('phone-sms-dialpad-entry')));
    await tester.pumpAndSettle();
    for (final key in ['1', '0', '0', '8', '6']) {
      await tester.tap(find.byKey(ValueKey('dialpad-key-$key')));
    }
    await tester.pumpAndSettle();
    expect(find.text('10086'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('dialpad-call')));
    await tester.pumpAndSettle();
    expect(dialed, contains('10086'));

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('phone-sms-mode-sms')));
    await tester.pumpAndSettle();
    expect(find.text('您的套餐余额为 10 元'), findsOneWidget);
    expect(find.text('快递已到驿站'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);

    await tester.tap(find.text('10086'));
    await tester.pumpAndSettle();
    expect(find.text('欢迎使用中国移动'), findsOneWidget);
    expect(readThreads, contains(1));

    await tester.enterText(
      find.byKey(const ValueKey('thread-input')),
      '收到，谢谢',
    );
    await tester.tap(find.byKey(const ValueKey('thread-send')));
    await tester.pumpAndSettle();
    expect(sent, hasLength(1));
    expect(sent.first['address'], '10086');
    expect(sent.first['body'], '收到，谢谢');
    expect(find.text('收到，谢谢'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('1'), findsNothing);

    await tester.tap(
      find.byKey(const ValueKey('phone-sms-new-message-entry')),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      '+86 138 0013 8000',
    );
    await tester.tap(
      find.descendant(of: find.byType(AlertDialog), matching: find.text('确认')),
    );
    await tester.pumpAndSettle();
    expect(find.text('13800138000'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('thread-input')),
      '你好',
    );
    await tester.tap(find.byKey(const ValueKey('thread-send')));
    await tester.pumpAndSettle();
    expect(sent, hasLength(2));
    expect(sent.last['address'], '13800138000');
    expect(sent.last['body'], '你好');
  });

  testWidgets('copies codes and opens links from message bubbles', (
    tester,
  ) async {
    installHandler();
    addTearDown(resetHandler);
    sizeView(tester);

    String? copied;
    final launcherCalls = <MethodCall>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map)['text'] as String?;
      }
      return null;
    });
    messenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/url_launcher'),
      (call) async {
        launcherCalls.add(call);
        return true;
      },
    );
    addTearDown(() {
      messenger.setMockMethodCallHandler(SystemChannels.platform, null);
      messenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/url_launcher'),
        null,
      );
    });

    await tester.pumpWidget(localizedApp(const PhoneSmsPage()));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('phone-sms-mode-sms')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('10086'));
    await tester.pumpAndSettle();

    await tester.tapOnText(find.textRange.ofSubstring('234567'));
    await tester.pumpAndSettle();
    expect(copied, '234567');
    expect(find.text('验证码已复制'), findsOneWidget);

    await tester.tapOnText(
      find.textRange.ofSubstring('https://u.10010.cn/uAapr'),
    );
    await tester.pumpAndSettle();
    expect(
      launcherCalls.any(
        (call) => call.arguments.toString().contains('u.10010.cn/uAapr'),
      ),
      isTrue,
    );
  });

  testWidgets('dials from the row icon and confirms on long press', (
    tester,
  ) async {
    installHandler();
    addTearDown(resetHandler);
    sizeView(tester);

    await tester.pumpWidget(localizedApp(const PhoneSmsPage()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('95555'));
    await tester.pumpAndSettle();
    expect(dialed, isEmpty);

    await tester.tap(find.byKey(const ValueKey('call-callback-11')));
    await tester.pumpAndSettle();
    expect(dialed, ['10086']);

    await tester.longPress(find.text('95555'));
    await tester.pumpAndSettle();
    expect(find.text('是否回拨该号码？'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(dialed, ['10086']);
    expect(find.text('是否回拨该号码？'), findsNothing);

    await tester.longPress(find.text('95555'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('回拨'));
    await tester.pumpAndSettle();
    expect(dialed, ['10086', '95555']);
  });

  testWidgets('swipes records open and deletes them', (tester) async {
    installHandler();
    addTearDown(resetHandler);
    sizeView(tester);

    await tester.pumpWidget(localizedApp(const PhoneSmsPage()));
    await tester.pumpAndSettle();

    await tester.drag(find.text('10086'), const Offset(-80, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('call-delete-11')));
    await tester.pumpAndSettle();
    expect(deletedCalls, [11]);
    expect(find.text('10086'), findsNothing);
    expect(find.text('95555'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('phone-sms-mode-sms')));
    await tester.pumpAndSettle();
    await tester.drag(find.text('您的套餐余额为 10 元'), const Offset(-80, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('conversation-delete-1')));
    await tester.pumpAndSettle();
    expect(deletedThreads, [1]);
    expect(find.text('您的套餐余额为 10 元'), findsNothing);
    expect(find.text('快递已到驿站'), findsOneWidget);
  });

  testWidgets('requests call log and SMS permissions', (tester) async {
    installHandler();
    callLogGranted = false;
    smsGranted = false;
    addTearDown(resetHandler);
    sizeView(tester);

    await tester.pumpWidget(localizedApp(const PhoneSmsPage()));
    await tester.pumpAndSettle();

    expect(find.text('需要通话记录权限'), findsOneWidget);
    expect(find.text('10086'), findsNothing);
    await tester.tap(find.text('授予权限'));
    await tester.pumpAndSettle();
    expect(permissionKinds, contains('callLog'));
    expect(find.text('10086'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('phone-sms-mode-sms')));
    await tester.pumpAndSettle();
    expect(find.text('需要短信权限'), findsOneWidget);
    await tester.tap(find.text('授予权限'));
    await tester.pumpAndSettle();
    expect(permissionKinds, contains('sms'));
    expect(find.text('您的套餐余额为 10 元'), findsOneWidget);
  });

  testWidgets('opens the dial pad for an incoming dial intent', (tester) async {
    installHandler();
    pendingDial = '13800138000';
    addTearDown(resetHandler);
    sizeView(tester);

    await tester.pumpWidget(localizedApp(const PhoneSmsPage()));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('dialpad-number')), findsOneWidget);
    expect(find.text('13800138000'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('dialpad-call')));
    await tester.pumpAndSettle();
    expect(dialed, contains('13800138000'));
  });
}
