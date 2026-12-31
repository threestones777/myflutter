import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intaroado/pages/call_blocker.dart';
import 'package:intaroado/pages/contacts.dart';
import 'package:intaroado/pages/home_page.dart';
import 'package:intaroado/pages/language_provider.dart';
import 'package:intaroado/pages/network_control.dart';
import 'package:intaroado/pages/phone_sms.dart';
import 'package:intaroado/pages/sms_thread.dart';
import 'package:intaroado/pages/theme_provider.dart';
import 'package:intaroado/services/app_theme.dart';
import 'package:intaroado/services/call_blocker_service.dart';
import 'package:intaroado/services/contacts_service.dart';
import 'package:intaroado/services/phone_sms_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'localized_app.dart';

void main() {
  final now = DateTime(2026, 12, 14, 10, 30).millisecondsSinceEpoch;

  late bool phoneDefault;
  late bool smsDefault;
  late bool callLogGranted;
  late bool smsGranted;
  late bool callGranted;
  late bool contactsGranted;
  late Map<String, String> contactNames;
  late bool writeContactsGranted;
  late bool readContactsGranted;
  late Map<Object?, Object?>? savedContact;
  late List<String> dialed;
  late List<Map<Object?, Object?>> sent;
  late List<int> readThreads;
  late List<String> permissionKinds;
  late List<int> deletedCalls;
  late List<int> deletedThreads;
  late List<int> deletedMessages;
  late int nextMessageId;
  late Set<String> blockedNumbers;
  late List<Map<Object?, Object?>> savedBlockRules;
  late Map<int, int> unread;
  late int stateCalls;
  Completer<void>? stateGate;
  Completer<void>? contactNamesGate;
  String? pendingDial;
  Map<Object?, Object?>? pendingOpen;
  Map<Object?, Object?>? pendingContact;

  final baseCallLog = [
    {'id': 10, 'number': '13500135000', 'date': now, 'duration': 0, 'type': 2},
    {'id': 11, 'number': '10086', 'date': now, 'duration': 35, 'type': 1},
    {
      'id': 12,
      'number': '95555',
      'date': now - 3600000,
      'duration': 0,
      'type': 3,
    },
  ];
  late List<Map<String, Object>> callLogEntries;
  final conversations = [
    {'threadId': 1, 'address': '10086', 'snippet': '您的套餐余额为 10 元', 'date': now},
    {
      'threadId': 2,
      'address': '10690001',
      'snippet': '快递已到驿站',
      'date': now - 7200000,
    },
  ];
  final threads = {
    1: [
      {
        'id': 101,
        'address': '10086',
        'body': '欢迎使用中国移动',
        'date': now - 60000,
        'type': 2,
      },
      {
        'id': 102,
        'address': '10086',
        'body': '您的套餐余额为 10 元',
        'date': now,
        'type': 1,
      },
      {
        'id': 103,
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
    'contactsGranted': contactsGranted,
  };

  void installHandler({bool ignoresMissedOnly = false}) {
    phoneDefault = false;
    smsDefault = true;
    callLogGranted = true;
    smsGranted = true;
    callGranted = true;
    contactsGranted = true;
    contactNames = {};
    callLogEntries = List.of(baseCallLog);
    writeContactsGranted = false;
    readContactsGranted = false;
    savedContact = null;
    dialed = [];
    sent = [];
    readThreads = [];
    permissionKinds = [];
    deletedCalls = [];
    deletedThreads = [];
    deletedMessages = [];
    nextMessageId = 1001;
    blockedNumbers = {};
    savedBlockRules = [];
    unread = {1: 1, 2: 0};
    stateCalls = 0;
    stateGate = null;
    contactNamesGate = null;
    pendingDial = null;
    pendingOpen = null;
    pendingContact = null;
    PhoneSmsService.incomingOpen.value = null;
    ContactsService.incomingOpen.value = null;

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(ContactsService.channel, (call) async {
          List<Map<String, Object?>> contacts() {
            return [
              for (final name in contactNames.values.toSet())
                {
                  'id': 9,
                  'name': name,
                  'phones': [
                    for (final entry in contactNames.entries)
                      if (entry.value == name) entry.key,
                  ],
                },
            ];
          }

          switch (call.method) {
            case 'getState':
              return {
                'supported': true,
                'readGranted': readContactsGranted,
                'writeGranted': writeContactsGranted,
              };
            case 'requestPermissions':
              if (call.arguments == 'write') writeContactsGranted = true;
              return {
                'supported': true,
                'readGranted': readContactsGranted,
                'writeGranted': writeContactsGranted,
              };
            case 'listContacts':
              return contacts();
            case 'getContact':
              final id = (call.arguments as num).toInt();
              for (final contact in contacts()) {
                if (contact['id'] == id) return contact;
              }
              return null;
            case 'saveContact':
              final args = Map<Object?, Object?>.from(call.arguments as Map);
              savedContact = args;
              final phones = (args['phones'] as List).cast<String>();
              if (args['id'] != null) {
                final original = contacts().firstWhere(
                  (item) => item['id'] == args['id'],
                );
                contactNames.removeWhere((_, name) => name == original['name']);
              }
              for (final phone in phones) {
                contactNames[phone] = args['name'] as String;
              }
              return {
                'id': args['id'] ?? 9,
                'name': args['name'],
                'phones': phones,
              };
            case 'takePendingOpen':
              return pendingContact;
            default:
              return null;
          }
        });

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(PhoneSmsService.channel, (call) async {
          switch (call.method) {
            case 'getState':
              stateCalls++;
              final gate = stateGate;
              if (gate != null) await gate.future;
              return state();
            case 'getCallLog':
              final args = call.arguments as Map?;
              final offset = (args?['offset'] as num?)?.toInt() ?? 0;
              final limit = (args?['limit'] as num?)?.toInt() ?? 50;
              final missedOnly =
                  !ignoresMissedOnly && args?['missedOnly'] == true;
              final all = callLogEntries.where((entry) {
                if (!callLogGranted || deletedCalls.contains(entry['id'])) {
                  return false;
                }
                return !missedOnly || const {3, 5, 6}.contains(entry['type']);
              }).toList();
              final entries = all.skip(offset).take(limit).toList();
              return {
                if (!ignoresMissedOnly) 'missedOnly': missedOnly,
                'entries': entries,
                'hasMore': offset + entries.length < all.length,
                'total': all.length,
              };
            case 'getPhoneAttributions':
              final numbers = (call.arguments as List).cast<String>();
              return {
                for (final number in numbers)
                  if (number == '13500135000')
                    number: {'province': '广东', 'city': '汕头', 'carrier': '移动'},
              };
            case 'getContactNames':
              final gate = contactNamesGate;
              if (gate != null) await gate.future;
              if (!contactsGranted) return <String, String>{};
              final numbers = (call.arguments as List).cast<String>();
              return {
                for (final number in numbers)
                  if (contactNames.containsKey(number))
                    number: contactNames[number]!,
              };
            case 'getConversations':
              return conversations
                  .where((item) => !deletedThreads.contains(item['threadId']))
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
            case 'getMessageThreadId':
              return call.arguments == 1001 ? 19 : null;
            case 'deleteConversation':
              deletedThreads.add((call.arguments as num).toInt());
              return null;
            case 'deleteMessage':
              deletedMessages.add((call.arguments as num).toInt());
              return null;
            case 'sendSms':
              sent.add(Map<Object?, Object?>.from(call.arguments as Map));
              return nextMessageId++;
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
              if (kind == 'contacts') contactsGranted = true;
              return state();
            case 'takePendingDialNumber':
              final value = pendingDial;
              pendingDial = null;
              return value;
            case 'takePendingOpen':
              final value = pendingOpen;
              pendingOpen = null;
              return value;
            default:
              return null;
          }
        });

    Map<String, Object?> blockerState() => {
      'supported': true,
      'roleHeld': true,
      'smsDefault': false,
      'enabled': true,
      'prefixes': <String>[],
      'exactNumbers': blockedNumbers.toList(),
      'whitelist': <String>[],
      'citiesMobile': <String>[],
      'citiesLandline': <String>[],
      'keywords': <String>[],
      'blockLog': <Object?>[],
    };

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(CallBlockerService.channel, (call) async {
          switch (call.method) {
            case 'getState':
              return blockerState();
            case 'saveRules':
              final args = Map<Object?, Object?>.from(call.arguments as Map);
              savedBlockRules.add(args);
              blockedNumbers = (args['exactNumbers'] as List)
                  .cast<String>()
                  .toSet();
              return blockerState();
            default:
              return null;
          }
        });
  }

  void resetHandler() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(PhoneSmsService.channel, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(ContactsService.channel, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(CallBlockerService.channel, null);
    PhoneSmsService.channel.setMethodCallHandler(null);
    PhoneSmsService.incomingOpen.value = null;
    ContactsService.incomingOpen.value = null;
  }

  void sizeView(WidgetTester tester) {
    tester.view.physicalSize = const Size(1000, 2200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  testWidgets('loads quietly without showing a spinner', (tester) async {
    installHandler();
    addTearDown(resetHandler);
    sizeView(tester);
    final gate = Completer<void>();
    stateGate = gate;

    await tester.pumpWidget(localizedApp(const PhoneSmsPage()));
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byKey(const ValueKey('phone-sms-mode-call')), findsOneWidget);
    expect(find.text('未设为默认电话应用'), findsNothing);
    expect(find.text('10086'), findsNothing);

    gate.complete();
    await tester.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('10086'), findsOneWidget);
    expect(find.text('95555'), findsOneWidget);
  });

  testWidgets('shows calls before saved contact names resolve', (tester) async {
    installHandler();
    contactNames = {'10086': '中国移动'};
    final gate = Completer<void>();
    contactNamesGate = gate;
    addTearDown(resetHandler);
    sizeView(tester);

    await tester.pumpWidget(localizedApp(const PhoneSmsPage()));
    await tester.pumpAndSettle();

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('10086'), findsOneWidget);
    expect(find.text('中国移动'), findsNothing);

    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('中国移动'), findsOneWidget);
    expect(find.text('10086'), findsOneWidget);
  });

  testWidgets('loads more call log entries lazily while showing the total', (
    tester,
  ) async {
    installHandler();
    callLogEntries = [
      for (var i = 0; i < 120; i++)
        {
          'id': 1000 + i,
          'number': '1380000${i.toString().padLeft(4, '0')}',
          'date': now - i * 60000,
          'duration': 0,
          'type': 2,
        },
    ];
    addTearDown(resetHandler);
    sizeView(tester);

    await tester.pumpWidget(localizedApp(const PhoneSmsPage()));
    await tester.pumpAndSettle();

    expect(find.text('120'), findsOneWidget);
    expect(find.text('13800000000'), findsOneWidget);
    expect(find.text('13800000049'), findsOneWidget);
    expect(find.text('13800000050'), findsNothing);

    final list = find.byType(ListView).first;
    await tester.drag(list, const Offset(0, -4000));
    await tester.pumpAndSettle();
    expect(find.text('13800000050'), findsOneWidget);
    expect(find.text('13800000099'), findsOneWidget);
    expect(find.text('13800000100'), findsNothing);

    await tester.drag(list, const Offset(0, -8000));
    await tester.pumpAndSettle();
    expect(find.text('13800000119'), findsOneWidget);
  });

  Future<void> chooseCallFilter(WidgetTester tester, String filter) async {
    await tester.tap(find.byKey(const ValueKey('call-log-filter')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('call-log-filter-$filter')));
    await tester.pumpAndSettle();
  }

  testWidgets('未接包含未接、拒接和拦截，跨页筛选并按筛选结果计数', (tester) async {
    installHandler();
    addTearDown(resetHandler);
    sizeView(tester);
    callLogEntries = [
      for (var i = 0; i < 101; i++)
        {
          'id': 1000 + i,
          'number': '1380000${i.toString().padLeft(4, '0')}',
          'date': now - i * 60000,
          'duration': 0,
          'type': i < 50 ? 2 : [3, 5, 6][i % 3],
        },
    ];
    await tester.pumpWidget(localizedApp(const PhoneSmsPage()));
    await tester.pumpAndSettle();
    expect(find.text('全部'), findsOneWidget);
    expect(find.text('101'), findsOneWidget);
    expect(find.text('13800000050'), findsNothing);

    await chooseCallFilter(tester, 'missed');
    expect(find.text('未接'), findsOneWidget);
    expect(find.text('51'), findsOneWidget);
    expect(find.text('13800000000'), findsNothing);
    expect(find.text('13800000050'), findsOneWidget);
    expect(find.text('13800000100'), findsNothing);

    await tester.drag(find.byType(ListView).first, const Offset(0, -4000));
    await tester.pumpAndSettle();
    expect(find.text('13800000100'), findsOneWidget);
  });

  testWidgets('旧版 Android 忽略未接筛选时，跨页排除呼入和呼出，切回全部恢复总数', (tester) async {
    installHandler(ignoresMissedOnly: true);
    addTearDown(resetHandler);
    sizeView(tester);
    callLogEntries = [
      for (var i = 0; i < 101; i++)
        {
          'id': 1000 + i,
          'number': '1380000${i.toString().padLeft(4, '0')}',
          'date': now - i * 60000,
          'duration': 0,
          'type': switch (i) {
            50 => 3,
            72 => 5,
            100 => 6,
            _ => i.isEven ? 2 : 1,
          },
        },
    ];
    await tester.pumpWidget(localizedApp(const PhoneSmsPage()));
    await tester.pumpAndSettle();
    expect(find.text('101'), findsOneWidget);

    await chooseCallFilter(tester, 'missed');
    expect(find.text('未接'), findsOneWidget);
    expect(find.text('101'), findsNothing);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('13800000000'), findsNothing);
    expect(find.text('13800000001'), findsNothing);
    expect(find.text('13800000050'), findsOneWidget);
    expect(find.text('13800000072'), findsOneWidget);
    expect(find.text('13800000100'), findsOneWidget);

    await chooseCallFilter(tester, 'all');
    expect(find.text('全部'), findsOneWidget);
    expect(find.text('101'), findsOneWidget);
    expect(find.text('13800000000'), findsOneWidget);
    expect(find.text('13800000001'), findsOneWidget);
  });

  testWidgets('旧版 Android 首屏恰好全是未接时，仍按筛选后的数量和偏移分页', (_) async {
    installHandler(ignoresMissedOnly: true);
    addTearDown(resetHandler);
    callLogEntries = [
      for (var i = 0; i < 503; i++)
        {
          ...baseCallLog.last,
          'id': i,
          'type': i < 50 || i == 502
              ? 3
              : i.isEven
              ? 1
              : 2,
        },
    ];
    const service = PhoneSmsService();
    final first = await service.getCallLog(missedOnly: true);
    expect(first.total, 51);
    expect(first.entries, hasLength(50));
    expect(first.hasMore, isTrue);
    final next = await service.getCallLog(missedOnly: true, offset: 50);
    expect(next.total, 51);
    expect(next.entries.single.id, 502);
    expect(next.hasMore, isFalse);
  });

  testWidgets('旧版 Android 忽略未接筛选且没有未接时显示空列表', (tester) async {
    installHandler(ignoresMissedOnly: true);
    addTearDown(resetHandler);
    sizeView(tester);
    callLogEntries.removeLast();
    await tester.pumpWidget(localizedApp(const PhoneSmsPage()));
    await tester.pumpAndSettle();

    await chooseCallFilter(tester, 'missed');
    expect(find.text('还没有未接来电。'), findsOneWidget);
    expect(find.text('10086'), findsNothing);
    expect(find.text('13500135000'), findsNothing);
    await chooseCallFilter(tester, 'all');
    expect(find.text('2'), findsOneWidget);
    expect(find.text('10086'), findsOneWidget);
  });

  testWidgets('切到短信后返回并刷新，保留未接分类并显示新增来电', (tester) async {
    installHandler();
    addTearDown(resetHandler);
    sizeView(tester);
    phoneDefault = true;
    tester.view.physicalSize = const Size(320, 680);
    await tester.pumpWidget(localizedApp(const PhoneSmsPage()));
    await tester.pumpAndSettle();
    await chooseCallFilter(tester, 'missed');
    await tester.tap(find.byKey(const ValueKey('phone-sms-mode-sms')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('call-log-filter')), findsNothing);
    expect(find.text('10086'), findsOneWidget);

    callLogEntries.insert(0, {
      ...baseCallLog.last,
      'number': '95566',
      'id': 13,
    });
    PhoneSmsService.incomingOpen.value = const PhoneSmsOpenTarget(
      kind: PhoneSmsOpenTarget.kindCalls,
    );
    await tester.pumpAndSettle();
    expect(find.text('未接'), findsOneWidget);
    expect(find.text('95566'), findsOneWidget);
    expect(find.text('95555'), findsOneWidget);
    expect(find.text('10086'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('未接分类全选只删除未接记录，清空后仍可切回全部', (tester) async {
    installHandler();
    addTearDown(resetHandler);
    sizeView(tester);
    await tester.pumpWidget(localizedApp(const PhoneSmsPage()));
    await tester.pumpAndSettle();
    await chooseCallFilter(tester, 'missed');
    expect(find.text('95555'), findsOneWidget);
    expect(find.text('10086'), findsNothing);
    for (final key in [
      'phone-sms-batch-delete',
      'phone-sms-select-all',
      'phone-sms-delete-selected',
      'batch-delete-confirm',
    ]) {
      await tester.tap(find.byKey(ValueKey(key)));
      await tester.pumpAndSettle();
    }
    expect(deletedCalls, [12]);
    expect(find.text('还没有未接来电。'), findsOneWidget);

    await chooseCallFilter(tester, 'all');
    expect(find.text('全部'), findsOneWidget);
    expect(find.text('10086'), findsOneWidget);
    expect(find.text('13500135000'), findsOneWidget);
    expect(find.text('95555'), findsNothing);
  });

  testWidgets('通话和短信列表无底部遮罩且延伸到屏幕底部，末行可滚至悬浮按钮上方', (tester) async {
    installHandler();
    addTearDown(resetHandler);
    sizeView(tester);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.padding = const FakeViewPadding(top: 24, bottom: 34);
    tester.view.viewPadding = tester.view.padding;
    phoneDefault = true;
    callLogEntries = [
      for (var i = 0; i < 24; i++)
        {...baseCallLog.first, 'id': 100 + i, 'number': '135001350$i'},
    ];
    final originalCount = conversations.length;
    addTearDown(() => conversations.length = originalCount);
    for (var i = 0; i < 24; i++) {
      conversations.add({
        ...conversations.first,
        'threadId': 100 + i,
        'address': '135001350$i',
      });
    }
    await tester.pumpWidget(
      localizedApp(HomePage(), theme: buildAppTheme(AppPalettes.festive)),
    );
    await tester.pumpAndSettle();

    final glass = find.byKey(const ValueKey('nav-glass-surface'));
    final page = find.byType(PhoneSmsPage);
    final list = find.byType(ListView).first;
    for (final mode in ['call', 'sms']) {
      await tester.tap(find.byKey(ValueKey('phone-sms-mode-$mode')));
      await tester.pumpAndSettle();
      final navTop = tester.getTopLeft(glass).dy;
      expect(tester.getBottomLeft(list).dy, tester.getBottomLeft(page).dy);
      expect(
        find.descendant(of: page, matching: find.byType(ShaderMask)),
        findsNothing,
      );
      await tester.drag(list, const Offset(0, -2400));
      await tester.pumpAndSettle();
      final button = find.byKey(
        ValueKey(
          mode == 'call'
              ? 'phone-sms-dialpad-entry'
              : 'phone-sms-new-message-entry',
        ),
      );
      expect(navTop - tester.getBottomLeft(button).dy, closeTo(30, .01));
      expect(
        tester.getBottomLeft(find.text('13500135023')).dy,
        lessThan(tester.getTopLeft(button).dy),
      );
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('keeps the phone page alive across tab switches', (tester) async {
    installHandler();
    addTearDown(resetHandler);
    sizeView(tester);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => LanguageProvider(null)),
          ChangeNotifierProvider(create: (_) => ThemeProvider(null)),
        ],
        child: localizedApp(HomePage()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(PhoneSmsPage), findsOneWidget);
    expect(find.text('10086'), findsOneWidget);
    final initialLoads = stateCalls;

    await tester.tap(find.byKey(const ValueKey('nav-mine')));
    await tester.pumpAndSettle();
    expect(find.byType(PhoneSmsPage), findsNothing);
    await tester.tap(find.byKey(const ValueKey('nav-phone-sms')));
    await tester.pumpAndSettle();
    expect(find.byType(PhoneSmsPage), findsOneWidget);
    expect(find.text('10086'), findsOneWidget);
    expect(stateCalls, initialLoads);
  });

  testWidgets('从通讯页进入拨号盘按玻璃背景切换状态栏，返回后恢复主题色顶栏', (tester) async {
    installHandler();
    addTearDown(resetHandler);
    sizeView(tester);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.padding = const FakeViewPadding(top: 24);
    for (final (palette, listIcons, dialIcons) in [
      (AppPalettes.breakfast, Brightness.dark, Brightness.dark),
      (AppPalettes.sky, Brightness.light, Brightness.dark),
      (AppPalettes.concrete, Brightness.light, Brightness.light),
    ]) {
      await tester.pumpWidget(
        localizedApp(const PhoneSmsPage(), theme: buildAppTheme(palette)),
      );
      await tester.pumpAndSettle();
      expect(SystemChrome.latestStyle!.statusBarIconBrightness, listIcons);
      await tester.tap(find.byKey(const ValueKey('phone-sms-dialpad-entry')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('dialpad-number')), findsOneWidget);
      final style = SystemChrome.latestStyle!;
      expect(style.statusBarColor, Colors.transparent);
      expect(style.statusBarIconBrightness, dialIcons, reason: palette.nameZh);
      expect(style.statusBarBrightness, palette.brightness);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(SystemChrome.latestStyle!.statusBarIconBrightness, listIcons);
    }
  });

  testWidgets('短信阅读页状态栏随顶栏切换，返回后恢复列表配色', (tester) async {
    installHandler();
    addTearDown(resetHandler);
    sizeView(tester);
    tester.view.padding = const FakeViewPadding(top: 24);
    for (final palette in AppPalettes.all) {
      await tester.pumpWidget(
        localizedApp(const PhoneSmsPage(), theme: buildAppTheme(palette)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('phone-sms-mode-sms')));
      await tester.pumpAndSettle();
      final listIcons = SystemChrome.latestStyle!.statusBarIconBrightness;
      await tester.tap(find.text('10086'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('thread-input')), findsOneWidget);
      final style = SystemChrome.latestStyle!;
      expect(style.statusBarColor, Colors.transparent);
      expect(
        style.statusBarIconBrightness,
        palette.isDark ? Brightness.light : Brightness.dark,
        reason: palette.nameZh,
      );
      expect(style.statusBarBrightness, palette.brightness);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(SystemChrome.latestStyle!.statusBarIconBrightness, listIcons);
    }
  });

  testWidgets('已保存联系人的短信关闭菜单后，点左上角返回区一次回到短信列表', (tester) async {
    installHandler();
    addTearDown(resetHandler);
    sizeView(tester);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.padding = const FakeViewPadding(top: 24, bottom: 24);
    tester.view.viewPadding = tester.view.padding;
    contactNames['10086'] = '示例联系人';
    await tester.pumpWidget(
      localizedApp(HomePage(), theme: buildAppTheme(AppPalettes.festive)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('phone-sms-mode-sms')));
    await tester.pumpAndSettle();
    for (final x in [32.0, 6.0, 58.0]) {
      await tester.tap(find.text('示例联系人'));
      await tester.pumpAndSettle();
      if (x == 32) {
        await tester.enterText(
          find.byKey(const ValueKey('thread-input')),
          '草稿',
        );
        final oldBar = tester.element(find.byType(AppBar));
        unawaited(tester.binding.reassembleApplication());
        await tester.pumpAndSettle();
        expect(oldBar.mounted, isFalse);
        expect(find.text('草稿'), findsOneWidget);
      }
      expect(find.byKey(const ValueKey('thread-call')), findsOneWidget);
      expect(find.byKey(const ValueKey('thread-more')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('thread-more')));
      await tester.pumpAndSettle();
      expect(find.text('编辑联系人'), findsOneWidget);
      await tester.tapAt(const Offset(120, 400));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('thread-input')));
      await tester.pumpAndSettle();
      final center = tester.getCenter(find.byType(BackButton));
      await tester.tapAt(Offset(x, center.dy));
      await tester.pumpAndSettle();
      expect(find.byType(SmsThreadPage), findsNothing, reason: 'x = $x');
      expect(find.text('快递已到驿站'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
    expect(sent, isEmpty);
    expect(dialed, isEmpty);
  });

  testWidgets('短信标题分行，窄屏大字和键盘下输入框仍可多行编辑', (tester) async {
    installHandler();
    addTearDown(resetHandler);
    sizeView(tester);
    tester.view.physicalSize = const Size(320, 640);
    tester.view.padding = const FakeViewPadding(top: 24);
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    const name = '例子通讯录中很长的联系人名称';
    const number = '13500135000';
    await tester.pumpWidget(
      localizedApp(const SmsThreadPage(address: number, contactName: name)),
    );
    await tester.pumpAndSettle();
    final bar = tester.widget<AppBar>(find.byType(AppBar));
    expect(
      tester.getSize(find.byWidget(bar.flexibleSpace!)),
      tester.getSize(find.byType(AppBar)),
    );
    expect(
      tester.getBottomLeft(find.text(name)).dy,
      lessThan(tester.getTopLeft(find.text(number)).dy),
    );
    expect(find.text('广东 汕头 移动'), findsOneWidget);
    final composer = find.byKey(const ValueKey('thread-composer'));
    final input = find.byKey(const ValueKey('thread-input'));
    final send = find.byKey(const ValueKey('thread-send'));
    final initial = tester.getRect(composer);
    expect(initial.left, greaterThan(0));
    expect(initial.right, lessThan(320));
    expect(tester.widget<IconButton>(send).onPressed, isNull);
    tester.view.viewInsets = const FakeViewPadding(bottom: 240);
    await tester.enterText(input, '第一行\n第二行\n第三行\n第四行');
    await tester.pumpAndSettle();
    final expanded = tester.getRect(composer);
    expect(expanded.bottom, lessThanOrEqualTo(400));
    expect(expanded.height, greaterThan(initial.height));
    expect(expanded.contains(tester.getCenter(send)), isTrue);
    expect(tester.widget<IconButton>(send).onPressed, isNotNull);
    expect(tester.takeException(), isNull);
  });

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

    await tester.enterText(find.byKey(const ValueKey('thread-input')), '收到，谢谢');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('thread-send')));
    await tester.pumpAndSettle();
    expect(sent, hasLength(1));
    expect(sent.first['address'], '10086');
    expect(sent.first['body'], '收到，谢谢');
    expect(find.text('收到，谢谢'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('1'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('phone-sms-new-message-entry')));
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
    await tester.enterText(find.byKey(const ValueKey('thread-input')), '你好');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('thread-send')));
    await tester.pumpAndSettle();
    expect(sent, hasLength(2));
    expect(sent.last['address'], '13800138000');
    expect(sent.last['body'], '你好');
  });

  testWidgets('picks a recipient from contacts in the new message dialog', (
    tester,
  ) async {
    installHandler();
    contactNames = {'17012345678': '张三'};
    addTearDown(resetHandler);
    sizeView(tester);

    await tester.pumpWidget(localizedApp(const PhoneSmsPage()));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('phone-sms-mode-sms')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('phone-sms-new-message-entry')));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.contacts_outlined));
    await tester.pumpAndSettle();
    expect(find.text('张三'), findsOneWidget);
    expect(find.text('17012345678'), findsOneWidget);

    await tester.tap(find.text('17012345678'));
    await tester.pumpAndSettle();

    final field = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextField),
    );
    expect(tester.widget<TextField>(field).controller?.text, '17012345678');

    await tester.tap(
      find.descendant(of: find.byType(AlertDialog), matching: find.text('确认')),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('thread-input')), findsOneWidget);
  });

  Future<void> openThreadMenu(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('thread-more')));
    await tester.pumpAndSettle();
  }

  Future<void> tapThreadMenu(WidgetTester tester, String label) async {
    await openThreadMenu(tester);
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  void expectSavedContactMenu() {
    expect(find.text('编辑联系人'), findsOneWidget);
    expect(find.text('删除'), findsOneWidget);
    expect(find.text('新建联系人'), findsNothing);
    expect(find.text('更新已有联系人'), findsNothing);
    expect(find.text('添加到黑名单'), findsNothing);
    expect(find.text('移出黑名单'), findsNothing);
  }

  testWidgets('已存号码的短信菜单直接编辑对应联系人，改名后刷新标题并保留全部号码', (tester) async {
    installHandler();
    addTearDown(resetHandler);
    sizeView(tester);
    contactNames = {'01055500001': '示例联系人', '10086': '示例联系人'};
    await tester.pumpWidget(
      localizedApp(const SmsThreadPage(address: '10086', threadId: 1)),
    );
    await tester.pumpAndSettle();
    await openThreadMenu(tester);
    expectSavedContactMenu();
    await tester.tap(find.text('编辑联系人'));
    await tester.pumpAndSettle();
    expect(find.byType(ContactsPage), findsNothing);
    expect(
      tester.widget<ContactEditPage>(find.byType(ContactEditPage)).contactId,
      9,
    );
    await tester.enterText(
      find.byKey(const ValueKey('contact-name-input')),
      '新名称',
    );
    await tester.tap(find.byKey(const ValueKey('contact-save')));
    await tester.pumpAndSettle();
    expect(savedContact?['id'], 9);
    expect(savedContact?['phones'], ['01055500001', '10086']);
    expect(find.text('新名称'), findsOneWidget);
    expect(find.text('示例联系人'), findsNothing);
    expect(savedBlockRules, isEmpty);
    expect(deletedThreads, isEmpty);
  });

  testWidgets('已存的带国家码短信号码可直接编辑，菜单不显示移出黑名单', (tester) async {
    installHandler();
    addTearDown(resetHandler);
    sizeView(tester);
    contactNames['13500135000'] = '示例联系人';
    blockedNumbers.add('13500135000');
    await tester.pumpWidget(
      localizedApp(
        const SmsThreadPage(address: '+86 135 0013 5000', contactName: '示例联系人'),
      ),
    );
    await tester.pumpAndSettle();
    await openThreadMenu(tester);
    expectSavedContactMenu();
    await tester.tap(find.text('编辑联系人'));
    await tester.pumpAndSettle();
    expect(find.text('13500135000'), findsOneWidget);
    expect(savedContact, isNull);
    expect(blockedNumbers, {'13500135000'});
  });

  testWidgets('短信联系人查询完成前不弹出陌生号码菜单，换号后恢复陌生号码操作', (tester) async {
    installHandler();
    addTearDown(resetHandler);
    sizeView(tester);
    contactNames['10086'] = '示例联系人';
    final gate = contactNamesGate = Completer<void>();
    await tester.pumpWidget(
      localizedApp(const SmsThreadPage(address: '10086', threadId: 1)),
    );
    await openThreadMenu(tester);
    expect(find.text('添加到黑名单'), findsNothing);
    expect(find.text('新建联系人'), findsNothing);
    gate.complete();
    await tester.pumpAndSettle();
    await tapThreadMenu(tester, '编辑联系人');
    await tester.enterText(
      find.byKey(const ValueKey('contact-phone-input-0')),
      '10010',
    );
    await tester.tap(find.byKey(const ValueKey('contact-save')));
    await tester.pumpAndSettle();
    expect(find.text('示例联系人'), findsNothing);
    expect(find.text('10086'), findsOneWidget);
    await openThreadMenu(tester);
    expect(find.text('新建联系人'), findsOneWidget);
    expect(find.text('更新已有联系人'), findsOneWidget);
    expect(find.text('添加到黑名单'), findsOneWidget);
    expect(find.text('编辑联系人'), findsNothing);
  });

  testWidgets('短信顶栏可以拨号、新建联系人，保存后立刻更新姓名', (tester) async {
    installHandler();
    addTearDown(resetHandler);
    sizeView(tester);
    tester.view.physicalSize = const Size(360, 800);
    await tester.pumpWidget(
      localizedApp(const SmsThreadPage(address: '10086', threadId: 1)),
    );
    await tester.pumpAndSettle();
    expect(dialed, isEmpty);
    await tester.tap(find.byKey(const ValueKey('thread-call')));
    await tester.pumpAndSettle();
    expect(dialed, ['10086']);
    await tapThreadMenu(tester, '新建联系人');
    expect(find.byType(ContactEditPage), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(ContactEditPage),
        matching: find.text('10086'),
      ),
      findsOneWidget,
    );
    expect(savedContact, isNull);
    await tester.enterText(
      find.byKey(const ValueKey('contact-name-input')),
      '示例客服',
    );
    await tester.tap(find.byKey(const ValueKey('contact-save')));
    await tester.pumpAndSettle();
    expect(savedContact!['phones'], ['10086']);
    expect(
      find.descendant(of: find.byType(AppBar), matching: find.text('示例客服')),
      findsOneWidget,
    );
    await openThreadMenu(tester);
    expectSavedContactMenu();
    expect(tester.takeException(), isNull);
  });

  testWidgets('短信菜单可选择已有联系人并追加号码，原号码保留', (tester) async {
    installHandler();
    addTearDown(resetHandler);
    sizeView(tester);
    readContactsGranted = true;
    contactNames['01055500001'] = '示例联系人';
    await tester.pumpWidget(
      localizedApp(const SmsThreadPage(address: '10086', threadId: 1)),
    );
    await tester.pumpAndSettle();
    await tapThreadMenu(tester, '更新已有联系人');
    await tester.tap(find.byKey(const ValueKey('contact-row-9')));
    await tester.pumpAndSettle();
    expect(savedContact, isNull);
    await tester.tap(find.byKey(const ValueKey('contact-save')));
    await tester.pumpAndSettle();
    expect(savedContact!['id'], 9);
    expect(savedContact!['phones'], ['01055500001', '10086']);
    expect(find.byType(ContactsPage), findsNothing);
    expect(find.text('示例联系人'), findsOneWidget);
    await openThreadMenu(tester);
    expectSavedContactMenu();
  });

  testWidgets('短信菜单复用黑名单，未设默认短信时提示设置，支持移出', (tester) async {
    installHandler();
    addTearDown(resetHandler);
    sizeView(tester);
    blockedNumbers.add('10016');
    await tester.pumpWidget(
      localizedApp(const SmsThreadPage(address: '+86 10086', threadId: 1)),
    );
    await tester.pumpAndSettle();
    await tapThreadMenu(tester, '添加到黑名单');
    expect(blockedNumbers, {'10016', '10086'});
    expect(find.textContaining('请在骚扰拦截中开启短信拦截'), findsOneWidget);
    await tapThreadMenu(tester, '移出黑名单');
    expect(blockedNumbers, {'10016'});
    expect(savedBlockRules, hasLength(2));
    expect(deletedThreads, isEmpty);
  });

  testWidgets('短信菜单删除整段会话须确认，删除后返回并刷新列表', (tester) async {
    installHandler();
    addTearDown(resetHandler);
    sizeView(tester);
    await tester.pumpWidget(localizedApp(const PhoneSmsPage()));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('phone-sms-mode-sms')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('10086'));
    await tester.pumpAndSettle();
    await tapThreadMenu(tester, '删除');
    expect(find.textContaining('与 10086 的全部短信'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('conversation-delete-cancel')));
    await tester.pumpAndSettle();
    expect(deletedThreads, isEmpty);
    expect(find.byType(SmsThreadPage), findsOneWidget);
    await tapThreadMenu(tester, '删除');
    await tester.tap(find.byKey(const ValueKey('conversation-delete-confirm')));
    await tester.pumpAndSettle();
    expect(deletedThreads, [1]);
    expect(deletedMessages, isEmpty);
    expect(find.byType(SmsThreadPage), findsNothing);
    expect(find.text('您的套餐余额为 10 元'), findsNothing);
    expect(find.text('快递已到驿站'), findsOneWidget);
  });

  testWidgets('新会话先发送再删除时，按保存后的短信 ID 查找所属会话', (tester) async {
    installHandler();
    addTearDown(resetHandler);
    sizeView(tester);
    await tester.pumpWidget(
      localizedApp(const SmsThreadPage(address: '10600002')),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('thread-input')), '测试');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('thread-send')));
    await tester.pumpAndSettle();
    await tapThreadMenu(tester, '删除');
    await tester.tap(find.byKey(const ValueKey('conversation-delete-confirm')));
    await tester.pumpAndSettle();
    expect(deletedThreads, [19]);
    expect(find.text('测试'), findsNothing);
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

    await tester.tap(find.text('显示原文'));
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

  testWidgets('long-press opens copy and delete actions on one message', (
    tester,
  ) async {
    installHandler();
    addTearDown(resetHandler);
    sizeView(tester);

    String? copied;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map)['text'] as String?;
      }
      return null;
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(SystemChannels.platform, null);
    });

    await tester.pumpWidget(localizedApp(const PhoneSmsPage()));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('phone-sms-mode-sms')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('10086'));
    await tester.pumpAndSettle();

    const copyKey = ValueKey('message-action-copy');
    const deleteKey = ValueKey('message-action-delete');
    expect(find.byKey(copyKey), findsNothing);
    expect(find.byKey(deleteKey), findsNothing);

    const received = '您的套餐余额为 10 元';
    await tester.longPress(find.text(received));
    await tester.pumpAndSettle();
    expect(find.byKey(copyKey), findsOneWidget);
    expect(find.byKey(deleteKey), findsOneWidget);

    // 收到的短信：操作图标出现在气泡右边。
    final receivedBubble = tester.getRect(find.text(received));
    final receivedDelete = tester.getRect(find.byKey(deleteKey));
    expect(receivedDelete.left, greaterThanOrEqualTo(receivedBubble.right));

    await tester.tap(find.byKey(copyKey));
    await tester.pumpAndSettle();
    expect(copied, received);
    expect(find.text('短信内容已复制'), findsOneWidget);
    expect(find.byKey(copyKey), findsNothing);
    expect(find.byKey(deleteKey), findsNothing);

    // 自己发出的短信：操作图标出现在气泡左边。
    const sentBody = '欢迎使用中国移动';
    await tester.longPress(find.text(sentBody));
    await tester.pumpAndSettle();
    expect(find.byKey(copyKey), findsOneWidget);
    final sentBubble = tester.getRect(find.text(sentBody));
    final sentDelete = tester.getRect(find.byKey(deleteKey));
    expect(sentDelete.right, lessThanOrEqualTo(sentBubble.left));

    // 同一条短信再次长按可收起图标。
    await tester.longPress(find.text(sentBody));
    await tester.pumpAndSettle();
    expect(find.byKey(copyKey), findsNothing);
    expect(find.byKey(deleteKey), findsNothing);

    // 删除前先弹出确认弹窗，取消不会删除。
    await tester.longPress(find.text(received));
    await tester.pumpAndSettle();
    expect(find.byKey(deleteKey), findsOneWidget);
    await tester.tap(find.byKey(deleteKey));
    await tester.pumpAndSettle();
    expect(find.text('确定删除这条短信吗？'), findsOneWidget);
    expect(deletedMessages, isEmpty);
    await tester.tap(find.byKey(const ValueKey('message-delete-cancel')));
    await tester.pumpAndSettle();
    expect(deletedMessages, isEmpty);
    expect(find.text(received), findsOneWidget);
    expect(find.byKey(deleteKey), findsNothing);

    await tester.longPress(find.text(received));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(deleteKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('message-delete-confirm')));
    await tester.pumpAndSettle();
    expect(deletedMessages, [102]);
    expect(find.text(received), findsNothing);
    expect(find.byKey(deleteKey), findsNothing);
    expect(find.text(sentBody), findsOneWidget);
  });

  testWidgets('通话记录发短信可按带区号的号码打开已保存联系人的历史会话', (tester) async {
    installHandler();
    smsGranted = false;
    addTearDown(resetHandler);
    sizeView(tester);
    callLogEntries[1] = {...baseCallLog[1], 'number': '+86 10086'};
    contactNames = {'+86 10086': '示例客服', '10086': '示例客服'};
    await tester.pumpWidget(localizedApp(const PhoneSmsPage()));
    await tester.pumpAndSettle();
    final sms = find.byKey(const ValueKey('call-action-sms-11'));
    expect(sms, findsNothing);
    await tester.tap(find.text('示例客服'));
    await tester.pumpAndSettle();
    await tester.tap(sms);
    await tester.pumpAndSettle();
    expect(permissionKinds, contains('sms'));
    expect(
      tester.widget<SmsThreadPage>(find.byType(SmsThreadPage)).threadId,
      1,
    );
    expect(find.text('示例客服'), findsOneWidget);
    expect(find.text('欢迎使用中国移动'), findsOneWidget);
    expect(readThreads, [1]);
    expect(sent, isEmpty);
    expect(dialed, isEmpty);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(SmsThreadPage), findsNothing);
    expect(sms, findsOneWidget);
  });

  testWidgets('未接记录发短信预填陌生号码，返回保留分类，批量选择时隐藏操作', (tester) async {
    installHandler();
    addTearDown(resetHandler);
    sizeView(tester);
    phoneDefault = true;
    tester.view.physicalSize = const Size(320, 700);
    await tester.pumpWidget(localizedApp(const PhoneSmsPage()));
    await tester.pumpAndSettle();
    await chooseCallFilter(tester, 'missed');
    await tester.tap(find.text('95555'));
    await tester.pumpAndSettle();
    final actions = [
      for (final action in ['copy', 'sms', 'add', 'block', 'delete'])
        find.byKey(ValueKey('call-action-$action-12')),
    ];
    final centers = actions.map(tester.getCenter).toList();
    expect(centers.map((p) => p.dy).toSet(), hasLength(1));
    expect(centers[1].dx, inExclusiveRange(centers[0].dx, centers[2].dx));
    await tester.tap(actions[1]);
    await tester.pumpAndSettle();
    final thread = tester.widget<SmsThreadPage>(find.byType(SmsThreadPage));
    expect(thread.address, '95555');
    expect(thread.threadId, isNull);
    final input = tester.widget<TextField>(
      find.byKey(const ValueKey('thread-input')),
    );
    expect(input.controller!.text, isEmpty);
    expect(tester.testTextInput.isVisible, isTrue);
    expect(readThreads, isEmpty);
    expect(sent, isEmpty);
    expect(dialed, isEmpty);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('未接'), findsOneWidget);
    expect(find.text('95555'), findsOneWidget);
    expect(find.text('10086'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('phone-sms-batch-delete')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('call-select-12')), findsOneWidget);
    expect(actions[1], findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('不可发送短信的来电不展示发短信操作', (tester) async {
    installHandler();
    addTearDown(resetHandler);
    sizeView(tester);
    callLogEntries[1] = {...baseCallLog[1], 'number': '未知号码'};
    await tester.pumpWidget(localizedApp(const PhoneSmsPage()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('未知号码'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('call-action-copy-11')), findsOneWidget);
    expect(find.byKey(const ValueKey('call-action-sms-11')), findsNothing);
  });

  testWidgets('expands call actions for calling back, adding or deleting', (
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
    expect(find.byKey(const ValueKey('call-action-add-12')), findsOneWidget);

    // 回拨按钮在行上，无需展开。
    await tester.tap(find.byKey(const ValueKey('call-callback-12')));
    await tester.pumpAndSettle();
    expect(dialed, ['95555']);

    // 再次点按行收起操作区。
    await tester.tap(find.text('95555'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('call-action-add-12')), findsNothing);

    await tester.tap(find.text('95555'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('call-action-add-12')));
    await tester.pumpAndSettle();
    expect(find.byType(ContactEditPage), findsOneWidget);
    expect(find.text('新建联系人'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(ContactEditPage),
        matching: find.text('95555'),
      ),
      findsOneWidget,
    );
    expect(find.text('招商银行'), findsNothing);

    await tester.enterText(
      find.byKey(const ValueKey('contact-name-input')),
      '招商银行',
    );
    await tester.tap(find.byKey(const ValueKey('contact-save')));
    await tester.pumpAndSettle();
    expect(savedContact?['name'], '招商银行');
    expect(savedContact?['phones'], ['95555']);
    expect(find.byType(ContactEditPage), findsNothing);
    expect(find.text('招商银行'), findsOneWidget);
    expect(find.textContaining('95555'), findsOneWidget);

    // 已保存的号码不再显示「添加」和「骚扰拦截」，仍可回拨或删除。
    await tester.tap(find.text('招商银行'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('call-action-add-12')), findsNothing);
    expect(find.byKey(const ValueKey('call-action-block-12')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('call-callback-12')));
    await tester.pumpAndSettle();
    expect(dialed, ['95555', '95555']);

    await tester.tap(find.byKey(const ValueKey('call-action-delete-12')));
    await tester.pumpAndSettle();
    expect(find.text('确定删除这条通话记录吗？'), findsOneWidget);
    expect(deletedCalls, isEmpty);
    await tester.tap(find.byKey(const ValueKey('call-delete-cancel')));
    await tester.pumpAndSettle();
    expect(deletedCalls, isEmpty);
    expect(find.text('招商银行'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('call-action-delete-12')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('call-delete-confirm')));
    await tester.pumpAndSettle();
    expect(deletedCalls, [12]);
    expect(find.text('招商银行'), findsNothing);
  });

  testWidgets('edits the saved contact from call actions', (tester) async {
    installHandler();
    contactNames = {'95555': '招商银行'};
    addTearDown(resetHandler);
    sizeView(tester);

    await tester.pumpWidget(localizedApp(const PhoneSmsPage()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('招商银行'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('call-action-add-12')), findsNothing);
    expect(find.byKey(const ValueKey('call-action-edit-12')), findsOneWidget);
    expect(find.byKey(const ValueKey('call-action-block-12')), findsNothing);
    expect(find.byTooltip('编辑'), findsOneWidget);
    expect(
      tester.getCenter(find.byKey(const ValueKey('call-action-edit-12'))).dy,
      tester.getCenter(find.byKey(const ValueKey('call-action-delete-12'))).dy,
    );

    await tester.tap(find.byKey(const ValueKey('call-action-edit-12')));
    await tester.pumpAndSettle();
    expect(find.byType(ContactEditPage), findsOneWidget);
    expect(find.text('编辑联系人'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('contact-name-input')),
      '招商银行信用卡',
    );
    await tester.tap(find.byKey(const ValueKey('contact-save')));
    await tester.pumpAndSettle();

    expect(savedContact?['id'], 9);
    expect(savedContact?['name'], '招商银行信用卡');
    expect(savedContact?['phones'], ['95555']);
    expect(find.byType(ContactEditPage), findsNothing);
    expect(find.text('招商银行信用卡'), findsOneWidget);
  });

  testWidgets('blocks a call record number and can unblock it again', (
    tester,
  ) async {
    installHandler();
    addTearDown(resetHandler);
    sizeView(tester);

    await tester.pumpWidget(localizedApp(const PhoneSmsPage()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('95555'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('call-action-block-12')));
    await tester.pumpAndSettle();

    expect(savedBlockRules, hasLength(1));
    expect(savedBlockRules.single['exactNumbers'], ['95555']);
    expect(blockedNumbers, contains('95555'));
    expect(find.text('已将 95555 加入骚扰拦截'), findsOneWidget);
    expect(find.byTooltip('移除拦截'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('call-action-block-12')));
    await tester.pumpAndSettle();

    expect(savedBlockRules, hasLength(2));
    expect(savedBlockRules.last['exactNumbers'], isEmpty);
    expect(blockedNumbers, isEmpty);
    expect(find.text('已将 95555 移出骚扰拦截'), findsOneWidget);
    expect(find.byTooltip('骚扰拦截'), findsOneWidget);
  });

  for (final saved in [true, false]) {
    testWidgets('短信会话展开后可复制并拨打${saved ? '已保存联系人的号码' : '陌生号码'}', (tester) async {
      installHandler();
      addTearDown(resetHandler);
      sizeView(tester);
      tester.view.physicalSize = const Size(320, 700);
      if (saved) contactNames['10086'] = '示例客服';
      callGranted = saved;
      final copied = <String>[];
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copied.add((call.arguments as Map)['text'] as String);
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );

      await tester.pumpWidget(localizedApp(const PhoneSmsPage()));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('phone-sms-mode-sms')));
      await tester.pumpAndSettle();
      expect(find.text(saved ? '示例客服' : '10086'), findsOneWidget);
      final copy = find.byKey(const ValueKey('conversation-action-copy-1'));
      final call = find.byKey(const ValueKey('conversation-action-call-1'));
      expect(copy, findsNothing);
      expect(call, findsNothing);
      await tester.tap(find.byKey(const ValueKey('conversation-expand-1')));
      await tester.pumpAndSettle();

      final buttons = [
        copy,
        call,
        find.byKey(
          ValueKey(
            saved ? 'conversation-action-edit-1' : 'conversation-action-add-1',
          ),
        ),
        if (!saved) find.byKey(const ValueKey('conversation-action-block-1')),
        find.byKey(const ValueKey('conversation-delete-1')),
      ];
      final centers = buttons.map(tester.getCenter).toList();
      expect(centers.map((p) => p.dy).toSet(), hasLength(1));
      for (var i = 1; i < centers.length; i++) {
        expect(centers[i].dx, greaterThan(centers[i - 1].dx));
      }
      expect(copied, isEmpty);
      await tester.tap(copy);
      await tester.pumpAndSettle();
      expect(copied, ['10086']);
      expect(find.text('号码已复制'), findsOneWidget);
      expect(dialed, isEmpty);

      await tester.tap(call);
      await tester.pumpAndSettle();
      expect(dialed, ['10086']);
      if (!saved) expect(permissionKinds, contains('call'));
      expect(find.byType(SmsThreadPage), findsNothing);
      expect(find.byType(AlertDialog), findsNothing);
      expect(readThreads, isEmpty);
      expect(deletedThreads, isEmpty);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('expands conversation actions for adding contact and blocking', (
    tester,
  ) async {
    installHandler();
    addTearDown(resetHandler);
    sizeView(tester);

    await tester.pumpWidget(localizedApp(const PhoneSmsPage()));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('phone-sms-mode-sms')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('conversation-expand-1')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('conversation-action-add-1')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('conversation-action-block-1')),
      findsOneWidget,
    );
    expect(
      tester
          .getCenter(find.byKey(const ValueKey('conversation-action-add-1')))
          .dy,
      tester.getCenter(find.byKey(const ValueKey('conversation-delete-1'))).dy,
    );

    // 点击「骚扰拦截」加入黑名单，再次点击移出。
    await tester.tap(find.byKey(const ValueKey('conversation-action-block-1')));
    await tester.pumpAndSettle();
    expect(savedBlockRules, hasLength(1));
    expect(savedBlockRules.single['exactNumbers'], ['10086']);
    expect(find.text('已将 10086 加入骚扰拦截'), findsOneWidget);
    expect(find.byTooltip('移除拦截'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('conversation-action-block-1')));
    await tester.pumpAndSettle();
    expect(savedBlockRules, hasLength(2));
    expect(savedBlockRules.last['exactNumbers'], isEmpty);
    expect(find.text('已将 10086 移出骚扰拦截'), findsOneWidget);
    expect(find.byTooltip('骚扰拦截'), findsOneWidget);

    // 添加联系人后面板收起；已保存号码改为显示「编辑」，不再显示拦截。
    await tester.tap(find.byKey(const ValueKey('conversation-action-add-1')));
    await tester.pumpAndSettle();
    expect(find.byType(ContactEditPage), findsOneWidget);
    expect(find.text('新建联系人'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(ContactEditPage),
        matching: find.text('10086'),
      ),
      findsOneWidget,
    );
    await tester.enterText(
      find.byKey(const ValueKey('contact-name-input')),
      '中国移动',
    );
    await tester.tap(find.byKey(const ValueKey('contact-save')));
    await tester.pumpAndSettle();
    expect(find.byType(ContactEditPage), findsNothing);
    expect(find.text('中国移动'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('conversation-action-add-1')),
      findsNothing,
    );

    await tester.tap(find.byKey(const ValueKey('conversation-expand-1')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('conversation-action-add-1')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('conversation-action-edit-1')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('conversation-action-block-1')),
      findsNothing,
    );

    await tester.tap(find.byKey(const ValueKey('conversation-action-edit-1')));
    await tester.pumpAndSettle();
    expect(find.text('编辑联系人'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('contact-name-input')),
      '中国移动通信',
    );
    await tester.tap(find.byKey(const ValueKey('contact-save')));
    await tester.pumpAndSettle();
    expect(savedContact?['id'], 9);
    expect(savedContact?['name'], '中国移动通信');
    expect(savedContact?['phones'], ['10086']);
    expect(find.text('中国移动通信'), findsOneWidget);
  });

  testWidgets('expands records open and deletes them', (tester) async {
    installHandler();
    addTearDown(resetHandler);
    sizeView(tester);

    await tester.pumpWidget(localizedApp(const PhoneSmsPage()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('10086'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('call-action-delete-11')));
    await tester.pumpAndSettle();
    expect(find.text('确定删除这条通话记录吗？'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('call-delete-confirm')));
    await tester.pumpAndSettle();
    expect(deletedCalls, [11]);
    expect(find.text('10086'), findsNothing);
    expect(find.text('95555'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('phone-sms-mode-sms')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('conversation-expand-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('conversation-delete-1')));
    await tester.pumpAndSettle();
    expect(find.text('确定删除这条短信会话吗？'), findsOneWidget);
    expect(deletedThreads, isEmpty);
    await tester.tap(find.byKey(const ValueKey('conversation-delete-confirm')));
    await tester.pumpAndSettle();
    expect(deletedThreads, [1]);
    expect(find.text('您的套餐余额为 10 元'), findsNothing);
    expect(find.text('快递已到驿站'), findsOneWidget);
  });

  testWidgets('batch deletes selected call records with select all', (
    tester,
  ) async {
    installHandler();
    addTearDown(resetHandler);
    sizeView(tester);

    await tester.pumpWidget(localizedApp(const PhoneSmsPage()));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('phone-sms-batch-delete')));
    await tester.pumpAndSettle();

    expect(find.text('点按进行选择'), findsOneWidget);
    expect(find.byKey(const ValueKey('call-select-10')), findsOneWidget);
    expect(find.byKey(const ValueKey('call-delete-10')), findsNothing);

    // Select a single record, then deselect it.
    await tester.tap(find.byKey(const ValueKey('call-select-row-11')));
    await tester.pumpAndSettle();
    expect(find.text('已选 1 项'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('call-select-row-11')));
    await tester.pumpAndSettle();
    expect(find.text('已选 1 项'), findsNothing);

    // Select all and delete.
    await tester.tap(find.byKey(const ValueKey('phone-sms-select-all')));
    await tester.pumpAndSettle();
    expect(find.text('已选 3 项'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('phone-sms-delete-selected')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('batch-delete-confirm')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('batch-delete-confirm')));
    await tester.pumpAndSettle();

    expect(deletedCalls, [10, 11, 12]);
    expect(find.text('点按进行选择'), findsNothing);
    expect(find.text('10086'), findsNothing);
    expect(find.text('还没有通话记录。'), findsOneWidget);
  });

  testWidgets('batch deletes selected conversations', (tester) async {
    installHandler();
    addTearDown(resetHandler);
    sizeView(tester);

    await tester.pumpWidget(localizedApp(const PhoneSmsPage()));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('phone-sms-mode-sms')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('phone-sms-batch-delete')));
    await tester.pumpAndSettle();

    expect(find.text('点按进行选择'), findsOneWidget);
    expect(find.byKey(const ValueKey('conversation-select-1')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('conversation-select-row-1')));
    await tester.pumpAndSettle();
    expect(find.text('已选 1 项'), findsOneWidget);

    // Exiting selection cancels it without deleting anything.
    await tester.tap(find.byKey(const ValueKey('phone-sms-selection-exit')));
    await tester.pumpAndSettle();
    expect(find.text('点按进行选择'), findsNothing);
    expect(deletedThreads, isEmpty);

    await tester.tap(find.byKey(const ValueKey('phone-sms-batch-delete')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('phone-sms-select-all')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('phone-sms-delete-selected')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('batch-delete-confirm')));
    await tester.pumpAndSettle();

    expect(deletedThreads, [1, 2]);
    expect(find.text('您的套餐余额为 10 元'), findsNothing);
    expect(find.text('快递已到驿站'), findsNothing);
    expect(find.text('还没有短信。'), findsOneWidget);
  });

  testWidgets('floating delete appears when the card header scrolls away', (
    tester,
  ) async {
    installHandler();
    callLogEntries = [
      for (var i = 0; i < 80; i++)
        {
          'id': 2000 + i,
          'number': '1380000${i.toString().padLeft(4, '0')}',
          'date': now - i * 60000,
          'duration': 0,
          'type': 2,
        },
    ];
    addTearDown(resetHandler);
    sizeView(tester);

    await tester.pumpWidget(localizedApp(const PhoneSmsPage()));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('phone-sms-batch-delete')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('phone-sms-floating-delete')),
      findsNothing,
    );

    await tester.drag(find.byType(ListView).first, const Offset(0, -900));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('phone-sms-floating-delete')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('phone-sms-floating-delete')));
    await tester.pumpAndSettle();
    expect(find.text('点按进行选择'), findsOneWidget);
  });

  testWidgets('back to top appears after scrolling and returns to top', (
    tester,
  ) async {
    installHandler();
    callLogEntries = [
      for (var i = 0; i < 80; i++)
        {
          'id': 3000 + i,
          'number': '1370000${i.toString().padLeft(4, '0')}',
          'date': now - i * 60000,
          'duration': 0,
          'type': 2,
        },
    ];
    addTearDown(resetHandler);
    sizeView(tester);

    await tester.pumpWidget(localizedApp(const PhoneSmsPage()));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('phone-sms-back-to-top')), findsNothing);

    final list = find.byType(ListView).first;
    await tester.drag(list, const Offset(0, -4000));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('phone-sms-back-to-top')), findsOneWidget);
    expect(find.text('13700000060'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('phone-sms-back-to-top')));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    expect(find.text('13700000000'), findsOneWidget);
    expect(find.byKey(const ValueKey('phone-sms-back-to-top')), findsNothing);
  });

  testWidgets('floating delete also works on the SMS tab', (tester) async {
    installHandler();
    for (var i = 0; i < 60; i++) {
      conversations.add({
        'threadId': 100 + i,
        'address': '1390000${i.toString().padLeft(4, '0')}',
        'snippet': '测试短信 $i',
        'date': now - i * 60000,
      });
    }
    addTearDown(() {
      conversations.removeWhere((item) => (item['threadId'] as int) >= 100);
    });
    addTearDown(resetHandler);
    sizeView(tester);

    await tester.pumpWidget(localizedApp(const PhoneSmsPage()));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('phone-sms-mode-sms')));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('phone-sms-floating-delete')),
      findsNothing,
    );

    await tester.drag(find.byType(ListView).first, const Offset(0, -1200));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('phone-sms-floating-delete')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('phone-sms-floating-delete')));
    await tester.pumpAndSettle();
    expect(find.text('点按进行选择'), findsOneWidget);
    expect(find.byKey(const ValueKey('conversation-select-1')), findsOneWidget);
  });

  testWidgets('shows saved contact names for calls and messages', (
    tester,
  ) async {
    installHandler();
    contactNames = {'10086': '中国移动', '10690001': '菜鸟驿站'};
    addTearDown(resetHandler);
    sizeView(tester);

    await tester.pumpWidget(localizedApp(const PhoneSmsPage()));
    await tester.pumpAndSettle();

    expect(find.text('中国移动'), findsOneWidget);
    expect(find.text('10086'), findsOneWidget);
    expect(find.textContaining('10086'), findsOneWidget);
    expect(find.text('95555'), findsOneWidget);
    expect(find.text('13500135000'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('phone-sms-mode-sms')));
    await tester.pumpAndSettle();
    expect(find.text('中国移动'), findsOneWidget);
    expect(find.text('菜鸟驿站'), findsOneWidget);
    expect(find.text('10690001'), findsNothing);

    await tester.tap(find.text('中国移动'));
    await tester.pumpAndSettle();
    expect(find.text('欢迎使用中国移动'), findsOneWidget);
    expect(find.text('中国移动'), findsOneWidget);
    expect(find.text('10086'), findsOneWidget);
    expect(find.text('中国移动 · 10086'), findsNothing);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('菜鸟驿站'));
    await tester.pumpAndSettle();
    expect(find.text('菜鸟驿站'), findsOneWidget);
    expect(find.text('10690001'), findsOneWidget);
  });

  testWidgets('asks for contacts permission before showing saved names', (
    tester,
  ) async {
    installHandler();
    contactsGranted = false;
    contactNames = {'10086': '中国移动'};
    addTearDown(resetHandler);
    sizeView(tester);

    await tester.pumpWidget(localizedApp(const PhoneSmsPage()));
    await tester.pumpAndSettle();

    expect(find.text('需要通讯录权限'), findsOneWidget);
    expect(find.text('中国移动'), findsNothing);
    expect(find.text('10086'), findsOneWidget);

    await tester.tap(find.text('授予权限'));
    await tester.pumpAndSettle();
    expect(permissionKinds, contains('contacts'));
    expect(find.text('需要通讯录权限'), findsNothing);
    expect(find.text('中国移动'), findsOneWidget);
    expect(find.text('10086'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('phone-sms-mode-sms')));
    await tester.pumpAndSettle();
    expect(find.text('需要通讯录权限'), findsNothing);
    expect(find.text('中国移动'), findsOneWidget);
    expect(find.text('10690001'), findsOneWidget);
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

  testWidgets('opens the SMS thread from a pending notification tap', (
    tester,
  ) async {
    installHandler();
    pendingOpen = {'kind': 'sms', 'address': '10086', 'threadId': 1};
    addTearDown(resetHandler);
    sizeView(tester);

    await tester.pumpWidget(localizedApp(const PhoneSmsPage()));
    await tester.pumpAndSettle();

    expect(find.text('欢迎使用中国移动'), findsOneWidget);
    expect(find.text('您的套餐余额为 10 元'), findsOneWidget);
    expect(readThreads, contains(1));

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('您的套餐余额为 10 元'), findsOneWidget);
    expect(find.text('快递已到驿站'), findsOneWidget);
    expect(find.byKey(const ValueKey('phone-sms-dialpad-entry')), findsNothing);
  });

  testWidgets('matches the conversation by address without a thread id', (
    tester,
  ) async {
    installHandler();
    pendingOpen = {'kind': 'sms', 'address': '10086'};
    addTearDown(resetHandler);
    sizeView(tester);

    await tester.pumpWidget(localizedApp(const PhoneSmsPage()));
    await tester.pumpAndSettle();

    expect(find.text('欢迎使用中国移动'), findsOneWidget);
    expect(readThreads, contains(1));
  });

  testWidgets('加载中同一会话先后收到两次打开请求，点击返回不会留在重复的短信页', (tester) async {
    installHandler();
    addTearDown(resetHandler);
    sizeView(tester);
    final gate = stateGate = Completer<void>();
    await tester.pumpWidget(localizedApp(const PhoneSmsPage()));
    PhoneSmsService.incomingOpen.value = const PhoneSmsOpenTarget(
      kind: 'sms',
      address: '10086',
    );
    PhoneSmsService.incomingOpen.value = const PhoneSmsOpenTarget(
      kind: 'sms',
      address: '10086',
      threadId: 1,
    );
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('欢迎使用中国移动'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(SmsThreadPage), findsNothing);
    expect(find.text('快递已到驿站'), findsOneWidget);
    expect(readThreads, [1]);
  });

  testWidgets('handles notification taps while the page is open', (
    tester,
  ) async {
    installHandler();
    addTearDown(resetHandler);
    sizeView(tester);

    await tester.pumpWidget(localizedApp(const PhoneSmsPage()));
    await tester.pumpAndSettle();
    expect(find.text('95555'), findsOneWidget);

    PhoneSmsService.incomingOpen.value = const PhoneSmsOpenTarget(kind: 'sms');
    await tester.pumpAndSettle();
    expect(find.text('快递已到驿站'), findsOneWidget);
    expect(find.byType(BackButton), findsNothing);

    PhoneSmsService.incomingOpen.value = const PhoneSmsOpenTarget(
      kind: 'sms',
      address: '10086',
      threadId: 1,
    );
    await tester.pumpAndSettle();
    expect(find.text('欢迎使用中国移动'), findsOneWidget);
    expect(readThreads, contains(1));

    PhoneSmsService.incomingOpen.value = const PhoneSmsOpenTarget(
      kind: 'calls',
    );
    await tester.pumpAndSettle();
    expect(find.text('欢迎使用中国移动'), findsNothing);
    expect(
      find.byKey(const ValueKey('phone-sms-dialpad-entry')),
      findsOneWidget,
    );
    expect(find.text('95555'), findsOneWidget);
  });

  testWidgets('opens call blocker from the overflow menu', (tester) async {
    installHandler();
    addTearDown(resetHandler);
    const blockerChannel = MethodChannel('intaroado/call_blocker');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(blockerChannel, (call) async {
          switch (call.method) {
            case 'getState':
              return {
                'supported': true,
                'roleHeld': true,
                'smsDefault': true,
                'enabled': false,
                'prefixes': <Object?>[],
                'exactNumbers': <Object?>[],
                'whitelist': <Object?>[],
                'citiesMobile': <Object?>[],
                'citiesLandline': <Object?>[],
                'keywords': <Object?>[],
                'blockLog': <Object?>[],
                'dataVersion': '',
                'dataUpdated': '',
                'dataSource': '',
                'dataLicense': '',
              };
            case 'getCities':
              return {
                'version': '',
                'updated': '',
                'source': '',
                'license': '',
                'cities': <Object?>[],
              };
            default:
              return null;
          }
        });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(blockerChannel, null);
    });
    sizeView(tester);

    await tester.pumpWidget(localizedApp(const PhoneSmsPage()));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('phone-sms-more')));
    await tester.pumpAndSettle();
    expect(find.text('骚扰拦截'), findsOneWidget);

    await tester.tap(find.text('骚扰拦截'));
    await tester.pumpAndSettle();
    expect(find.byType(CallBlockerPage), findsOneWidget);
    expect(find.byKey(const ValueKey('blocker-back')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('blocker-back')));
    await tester.pumpAndSettle();
    expect(find.byType(CallBlockerPage), findsNothing);
    expect(find.byKey(const ValueKey('phone-sms-dialpad-entry')), findsWidgets);
  });

  testWidgets('opens network control below call blocker in the overflow menu', (
    tester,
  ) async {
    installHandler();
    addTearDown(resetHandler);
    const networkChannel = MethodChannel('intaroado/network_control');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(networkChannel, (call) async {
          switch (call.method) {
            case 'getApps':
              return <Object?>[];
            case 'getStatus':
              return {
                'installed': <Object?>[],
                'wifi': <Object?>[],
                'mobile': <Object?>[],
                'appliedWifi': <Object?>[],
                'appliedMobile': <Object?>[],
                'lockdown': false,
              };
            default:
              return null;
          }
        });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(networkChannel, null);
    });
    sizeView(tester);

    await tester.pumpWidget(localizedApp(const PhoneSmsPage()));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('phone-sms-more')));
    await tester.pumpAndSettle();
    expect(find.text('骚扰拦截'), findsOneWidget);
    expect(find.text('联网控制'), findsOneWidget);
    expect(
      tester.getCenter(find.text('联网控制')).dy,
      greaterThan(tester.getCenter(find.text('骚扰拦截')).dy),
    );

    await tester.tap(find.text('联网控制'));
    await tester.pumpAndSettle();
    expect(find.byType(NetworkControlPage), findsOneWidget);
    expect(find.byKey(const ValueKey('network-back')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('network-back')));
    await tester.pumpAndSettle();
    expect(find.byType(NetworkControlPage), findsNothing);
    expect(find.byKey(const ValueKey('phone-sms-more')), findsOneWidget);
  });

  testWidgets('opens contacts above call blocker in the overflow menu', (
    tester,
  ) async {
    installHandler();
    addTearDown(resetHandler);
    sizeView(tester);

    await tester.pumpWidget(localizedApp(const PhoneSmsPage()));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('phone-sms-more')));
    await tester.pumpAndSettle();
    expect(find.text('联系人'), findsOneWidget);
    expect(find.text('骚扰拦截'), findsOneWidget);
    expect(find.text('联网控制'), findsOneWidget);
    expect(
      tester.getCenter(find.text('联系人')).dy,
      lessThan(tester.getCenter(find.text('骚扰拦截')).dy),
    );
    expect(
      tester.getCenter(find.text('联网控制')).dy,
      greaterThan(tester.getCenter(find.text('骚扰拦截')).dy),
    );

    await tester.tap(find.text('联系人'));
    await tester.pumpAndSettle();
    expect(find.byType(ContactsPage), findsOneWidget);
    expect(find.text('需要通讯录权限'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('contacts-back')));
    await tester.pumpAndSettle();
    expect(find.byType(ContactsPage), findsNothing);
    expect(find.byKey(const ValueKey('phone-sms-more')), findsOneWidget);
  });
}
