import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intaroado/pages/call_blocker.dart';
import 'package:intaroado/services/call_blocker_service.dart';
import 'package:material_ui/material_ui.dart';

import 'localized_app.dart';

void main() {
  test('normalizes country codes, spaces and hyphens', () {
    expect(normalizePhoneNumber('+86 138 0013 8000'), '13800138000');
    expect(normalizePhoneNumber('+86-138-0013-8000'), '13800138000');
    expect(normalizePhoneNumber('0086 138 0013 8000'), '13800138000');
    expect(normalizePhoneNumber('8613800138000'), '13800138000');
    expect(normalizePhoneNumber('+86 21 1234 5678'), '02112345678');
    expect(normalizePhoneNumber('+86 755 1234 5678'), '075512345678');
    expect(normalizePhoneNumber('+86 400 123 4567'), '4001234567');
    expect(normalizePhoneNumber('10016'), '10016');
    expect(normalizePhoneNumber('10690079251201'), '10690079251201');
    expect(normalizePhoneNumber('1068313410000067'), '1068313410000067');
    expect(normalizePhoneNumber('anonymous'), isNull);
    expect(normalizePhoneNumber('12'), isNull);
  });

  test('normalizes custom prefixes', () {
    expect(normalizePrefix('95'), '95');
    expect(normalizePrefix(' 010 '), '010');
    expect(normalizePrefix('4008'), '4008');
    expect(normalizePrefix('1234567890'), '1234567890');
    expect(normalizePrefix('1'), isNull);
    expect(normalizePrefix('12345678901'), isNull);
    expect(normalizePrefix('+86 138'), isNull);
    expect(normalizePrefix('95abc'), isNull);
    expect(normalizePrefix(''), isNull);
  });

  test('短信发件人须为有效号码，不能把字母、邮箱或拨号指令中的数字当作号码', () {
    expect(normalizeSmsSender(' +86 138 0013 8000 '), '13800138000');
    expect(normalizeSmsSender('10086'), '10086');
    expect(normalizeSmsSender('ABC12345'), isNull);
    expect(normalizeSmsSender('12345@example.org'), isNull);
    expect(normalizeSmsSender('*123#'), isNull);
    expect(normalizeSmsSender(''), isNull);
  });

  test('normalizes keywords', () {
    expect(normalizeKeyword('  拒收请回复R  '), '拒收请回复R');
    expect(normalizeKeyword('退订'), '退订');
    expect(normalizeKeyword(''), isNull);
    expect(normalizeKeyword('   '), isNull);
    expect(normalizeKeyword('超' * 31), isNull);
  });

  testWidgets('Call blocker edits rules, cities, whitelist and log', (
    tester,
  ) async {
    const channel = CallBlockerService.channel;
    var enabled = false;
    var roleHeld = false;
    var smsDefault = false;
    var prefixes = <String>['17', '400'];
    var exact = <String>['10016'];
    var whitelist = <String>[];
    var keywords = <String>[];
    var citiesMobile = <String>{};
    var citiesLandline = <String>{};
    var log = <Map<String, Object?>>[
      {
        'time': DateTime(2026, 1, 1, 9, 30).millisecondsSinceEpoch,
        'number': '17012345678',
        'rule': 'cityMobile',
        'detail': '浙江|杭州',
        'type': 'call',
        'preview': '',
        'location': '浙江 杭州 移动',
        'name': '',
      },
      {
        'time': DateTime(2026, 1, 1, 10, 0).millisecondsSinceEpoch,
        'number': '10690001',
        'rule': 'smsKeyword',
        'detail': '拒收请回复R',
        'type': 'sms',
        'preview': '您的快递已到，拒收请回复R',
        'location': '北京 移动',
        'name': '快递助手',
      },
    ];
    final calls = <MethodCall>[];

    Map<String, Object?> state() => {
      'supported': true,
      'roleHeld': roleHeld,
      'smsDefault': smsDefault,
      'enabled': enabled,
      'prefixes': prefixes,
      'exactNumbers': exact,
      'whitelist': whitelist,
      'citiesMobile': citiesMobile.toList(),
      'citiesLandline': citiesLandline.toList(),
      'keywords': keywords,
      'blockLog': log,
      'dataVersion': '202502',
      'dataUpdated': '2025-02',
      'dataSource': 'EeeMt/phone-number-geo',
      'dataLicense': 'MIT',
    };

    final cities = [
      {
        'id': '北京|北京',
        'province': '北京',
        'city': '北京',
        'areaCodes': ['010'],
      },
      {
        'id': '浙江|杭州',
        'province': '浙江',
        'city': '杭州',
        'areaCodes': ['0571'],
      },
      {
        'id': '广东|深圳',
        'province': '广东',
        'city': '深圳',
        'areaCodes': ['0755'],
      },
    ];

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          final args = call.arguments is Map
              ? Map<Object?, Object?>.from(call.arguments as Map)
              : const <Object?, Object?>{};
          switch (call.method) {
            case 'getState':
              return state();
            case 'getCities':
              return {
                'version': '202502',
                'updated': '2025-02',
                'source': 'EeeMt/phone-number-geo',
                'license': 'MIT',
                'cities': cities,
              };
            case 'requestRole':
              roleHeld = true;
              return true;
            case 'requestSmsRole':
              smsDefault = true;
              return true;
            case 'setEnabled':
              enabled = call.arguments as bool;
              return state();
            case 'saveRules':
              prefixes = (args['prefixes'] as List? ?? const [])
                  .whereType<String>()
                  .toList();
              exact = (args['exactNumbers'] as List? ?? const [])
                  .whereType<String>()
                  .toList();
              whitelist = (args['whitelist'] as List? ?? const [])
                  .whereType<String>()
                  .toList();
              citiesMobile = (args['citiesMobile'] as List? ?? const [])
                  .whereType<String>()
                  .toSet();
              citiesLandline = (args['citiesLandline'] as List? ?? const [])
                  .whereType<String>()
                  .toSet();
              keywords = (args['keywords'] as List? ?? const [])
                  .whereType<String>()
                  .toList();
              return state();
            case 'clearBlockLog':
              final type = call.arguments as String?;
              log = type == null
                  ? []
                  : log.where((entry) => entry['type'] != type).toList();
              return state();
            default:
              return null;
          }
        });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
      channel.setMethodCallHandler(null);
    });

    await tester.pumpWidget(localizedApp(const CallBlockerPage()));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('blocker-info-button')));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text('读取失败或超时会自动放行。'), findsOneWidget);
    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);

    expect(find.text('骚扰拦截'), findsNothing);
    expect(find.text('已关闭'), findsNothing);
    expect(find.text('未获得来电筛选授权'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('blocker-enabled-switch')));
    await tester.pumpAndSettle();
    expect(find.text('已开启 · 响铃前按规则判断'), findsNothing);
    expect(find.text('来电筛选已授权'), findsOneWidget);
    expect(calls.any((call) => call.method == 'requestRole'), isTrue);
    expect(enabled, isTrue);

    expect(find.text('自定义号段'), findsOneWidget);
    expect(find.text('17'), findsOneWidget);
    expect(find.text('400'), findsOneWidget);
    expect(find.text('10016'), findsOneWidget);

    final addPrefix = find.byTooltip('添加号段');
    await tester.scrollUntilVisible(
      addPrefix,
      200,
      scrollable: find.descendant(
        of: find.byType(ListView),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(addPrefix);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      '95',
    );
    await tester.tap(
      find.descendant(of: find.byType(AlertDialog), matching: find.text('确认')),
    );
    await tester.pumpAndSettle();
    expect(prefixes, contains('95'));
    expect(find.text('95'), findsOneWidget);

    await tester.tap(find.byTooltip('删除').first);
    await tester.pumpAndSettle();
    expect(find.text('确定移除「17」吗？'), findsOneWidget);
    expect(prefixes, contains('17'));
    await tester.tap(find.byKey(const ValueKey('blocker-remove-confirm')));
    await tester.pumpAndSettle();
    expect(prefixes, isNot(contains('17')));
    expect(find.text('17'), findsNothing);

    await tester.tap(
      find.descendant(of: find.byType(TabBar), matching: find.text('城市')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('浙江'));
    await tester.pumpAndSettle();
    final hangzhouMobile = find.byKey(const ValueKey('city-浙江|杭州-mobile'));
    await tester.ensureVisible(hangzhouMobile);
    await tester.tap(hangzhouMobile);
    await tester.pumpAndSettle();
    expect(citiesMobile, contains('浙江|杭州'));
    expect(find.text('杭州 · 手机号'), findsOneWidget);

    await tester.tap(find.text('清除城市规则'));
    await tester.pumpAndSettle();
    expect(find.text('确定清除所有已选的城市规则吗？'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('blocker-city-clear-cancel')));
    await tester.pumpAndSettle();
    expect(citiesMobile, contains('浙江|杭州'));

    await tester.tap(
      find.descendant(of: find.byType(TabBar), matching: find.text('白名单')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('添加白名单号码'));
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
    expect(whitelist, contains('13800138000'));
    expect(find.text('13800138000'), findsOneWidget);

    await tester.tap(
      find.descendant(of: find.byType(TabBar), matching: find.text('记录')),
    );
    await tester.pumpAndSettle();
    expect(find.text('17012345678'), findsOneWidget);
    expect(find.textContaining('浙江 杭州 移动'), findsOneWidget);
    expect(find.textContaining('城市 · 手机号'), findsOneWidget);
    expect(find.text('命中：杭州'), findsOneWidget);
    expect(find.text('10690001'), findsNothing);

    await tester.longPress(find.text('17012345678'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);

    await tester.tap(find.byTooltip('清空记录'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: find.byType(AlertDialog), matching: find.text('确认')),
    );
    await tester.pumpAndSettle();
    expect(log.any((entry) => entry['type'] == 'call'), isFalse);
    expect(log.any((entry) => entry['type'] == 'sms'), isTrue);
    expect(find.text('还没有拦截记录。'), findsOneWidget);

    // Switch to SMS mode.
    await tester.tap(find.byKey(const ValueKey('blocker-mode-sms')));
    await tester.pumpAndSettle();
    expect(find.text('未设为默认短信应用'), findsWidgets);
    await tester.tap(
      find.descendant(of: find.byType(TabBar), matching: find.text('号段')),
    );
    await tester.pumpAndSettle();
    expect(find.text('短信与电话共用号段、完整号码和白名单规则；城市规则仅作用于电话。'), findsOneWidget);

    await tester.tap(find.text('设为默认短信应用'));
    await tester.pumpAndSettle();
    expect(calls.any((call) => call.method == 'requestSmsRole'), isTrue);
    expect(smsDefault, isTrue);
    expect(find.text('默认短信应用已授权'), findsOneWidget);
    expect(find.text('未设为默认短信应用'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('blocker-role-chip')));
    await tester.pumpAndSettle();
    expect(find.text('取消授权'), findsOneWidget);
    expect(find.textContaining('将短信应用切换为其他应用'), findsOneWidget);
    await tester.tap(find.text('关闭'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);

    await tester.tap(find.byKey(const ValueKey('blocker-role-chip')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('系统默认应用设置'));
    await tester.pumpAndSettle();
    expect(
      calls.any((call) => call.method == 'openDefaultAppsSettings'),
      isTrue,
    );
    expect(find.byType(AlertDialog), findsNothing);

    await tester.tap(
      find.descendant(of: find.byType(TabBar), matching: find.text('关键字')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('添加关键字'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      '拒收请回复R',
    );
    await tester.tap(
      find.descendant(of: find.byType(AlertDialog), matching: find.text('确认')),
    );
    await tester.pumpAndSettle();
    expect(keywords, contains('拒收请回复R'));
    expect(find.text('拒收请回复R'), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('keyword-拒收请回复R')),
        matching: find.byTooltip('删除'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('确定移除「拒收请回复R」吗？'), findsOneWidget);
    expect(keywords, contains('拒收请回复R'));
    await tester.tap(find.byKey(const ValueKey('blocker-remove-confirm')));
    await tester.pumpAndSettle();
    expect(keywords, isEmpty);
    expect(find.text('拒收请回复R'), findsNothing);

    await tester.tap(
      find.descendant(of: find.byType(TabBar), matching: find.text('记录')),
    );
    await tester.pumpAndSettle();
    expect(find.text('快递助手'), findsOneWidget);
    expect(find.text('10690001'), findsOneWidget);
    expect(find.textContaining('北京 移动'), findsOneWidget);
    expect(find.textContaining('· 关键字'), findsOneWidget);
    expect(find.text('“您的快递已到，拒收请回复R”'), findsOneWidget);
    expect(find.text('17012345678'), findsNothing);

    await tester.longPress(find.text('10690001'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text('短信内容'), findsOneWidget);
    expect(find.text('快递助手 · 10690001'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.textContaining('北京 移动'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('命中：拒收请回复R'),
      ),
      findsOneWidget,
    );
    expect(find.text('您的快递已到，拒收请回复R'), findsOneWidget);
    await tester.tap(find.text('关闭'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);

    await tester.tap(find.byTooltip('清空记录'));
    await tester.pumpAndSettle();
    expect(find.text('确定清空所有短信拦截记录吗？'), findsOneWidget);
    await tester.tap(
      find.descendant(of: find.byType(AlertDialog), matching: find.text('确认')),
    );
    await tester.pumpAndSettle();
    expect(log, isEmpty);
    expect(find.text('还没有拦截短信。'), findsOneWidget);
  });
}
