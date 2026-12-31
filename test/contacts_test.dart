import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intaroado/pages/contacts.dart';
import 'package:intaroado/pages/phone_sms.dart';
import 'package:intaroado/services/contacts_service.dart';
import 'package:intaroado/services/phone_sms_service.dart';
import 'package:material_ui/material_ui.dart';

import 'localized_app.dart';

void main() {
  late Map<int, Map<String, Object?>> contacts;
  late int nextId;
  late bool readGranted;
  late bool writeGranted;
  late List<String> permissionKinds;
  late List<int> deletedIds;
  late List<String> dialed;
  late int saveCalls;
  Map<Object?, Object?>? pendingContact;

  Map<String, Object?> contactsState() => {
    'supported': true,
    'readGranted': readGranted,
    'writeGranted': writeGranted,
  };

  Map<String, Object?> phoneState() => {
    'supported': true,
    'phoneDefault': true,
    'smsDefault': true,
    'callLogGranted': true,
    'callLogWriteGranted': true,
    'smsGranted': true,
    'callGranted': true,
    'contactsGranted': true,
  };

  void installMocks() {
    contacts = {
      1: {
        'id': 1,
        'name': '张三',
        'phones': ['17012345678', '13800138000'],
      },
      2: {
        'id': 2,
        'name': '李四',
        'phones': ['13900139000'],
      },
    };
    nextId = 3;
    readGranted = true;
    writeGranted = true;
    permissionKinds = [];
    deletedIds = [];
    dialed = [];
    saveCalls = 0;
    pendingContact = null;
    ContactsService.incomingOpen.value = null;
    PhoneSmsService.incomingOpen.value = null;
    PhoneSmsService.incomingDial.value = null;

    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(ContactsService.channel, (call) async {
      switch (call.method) {
        case 'getState':
          return contactsState();
        case 'requestPermissions':
          final kind = call.arguments as String;
          permissionKinds.add(kind);
          if (kind == 'read') readGranted = true;
          if (kind == 'write') writeGranted = true;
          return contactsState();
        case 'takePendingOpen':
          final value = pendingContact;
          pendingContact = null;
          return value;
        case 'listContacts':
          if (!readGranted) throw PlatformException(code: 'read_failed');
          return contacts.values.toList();
        case 'getContact':
          final id = (call.arguments as num).toInt();
          return contacts[id];
        case 'saveContact':
          if (!writeGranted) throw PlatformException(code: 'save_failed');
          saveCalls++;
          final args = Map<Object?, Object?>.from(call.arguments as Map);
          final rawId = args['id'];
          final id = rawId == null ? nextId++ : (rawId as num).toInt();
          final saved = {
            'id': id,
            'name': args['name'],
            'phones': List<String>.from(args['phones'] as List),
          };
          contacts[id] = saved;
          return saved;
        case 'deleteContact':
          if (!writeGranted) throw PlatformException(code: 'delete_failed');
          final id = (call.arguments as num).toInt();
          deletedIds.add(id);
          contacts.remove(id);
          return null;
        default:
          return null;
      }
    });
    messenger.setMockMethodCallHandler(PhoneSmsService.channel, (call) async {
      switch (call.method) {
        case 'getState':
          return phoneState();
        case 'getCallLog':
          return {'entries': <Object?>[], 'hasMore': false, 'total': 0};
        case 'getConversations':
          return <Object?>[];
        case 'getContactNames':
        case 'getPhoneAttributions':
          return <String, String>{};
        case 'requestPermissions':
          return phoneState();
        case 'takePendingDialNumber':
        case 'takePendingOpen':
          return null;
        case 'dial':
          dialed.add(call.arguments as String);
          return null;
        default:
          return null;
      }
    });
  }

  void resetMocks() {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(ContactsService.channel, null);
    messenger.setMockMethodCallHandler(PhoneSmsService.channel, null);
    ContactsService.incomingOpen.value = null;
    PhoneSmsService.incomingOpen.value = null;
    PhoneSmsService.incomingDial.value = null;
  }

  void sizeView(WidgetTester tester) {
    tester.view.physicalSize = const Size(1000, 2200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  testWidgets('lists, searches, opens and acts on contacts', (tester) async {
    installMocks();
    addTearDown(resetMocks);
    sizeView(tester);

    await tester.pumpWidget(localizedApp(const ContactsPage()));
    await tester.pumpAndSettle();
    expect(find.text('联系人'), findsOneWidget);
    expect(find.text('张三'), findsOneWidget);
    expect(find.text('李四'), findsOneWidget);
    expect(find.byKey(const ValueKey('contacts-add')), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('contacts-search')), '李');
    await tester.pumpAndSettle();
    expect(find.text('张三'), findsNothing);
    expect(find.text('李四'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('contacts-search')),
      '1380013',
    );
    await tester.pumpAndSettle();
    expect(find.text('张三'), findsOneWidget);
    expect(find.text('李四'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('contacts-search-clear')));
    await tester.pumpAndSettle();
    expect(find.text('李四'), findsOneWidget);
    expect(find.byKey(const ValueKey('contact-call-0')), findsNothing);

    // Tapping a row expands it in place with call, SMS, edit and delete.
    await tester.tap(find.byKey(const ValueKey('contact-row-1')));
    await tester.pumpAndSettle();
    expect(find.byType(ContactsPage), findsOneWidget);
    expect(find.text('张三'), findsOneWidget);
    expect(find.text('17012345678'), findsOneWidget);
    expect(find.text('13800138000'), findsOneWidget);
    expect(find.byKey(const ValueKey('contact-call-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('contact-sms-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('contact-edit')), findsOneWidget);
    expect(find.byKey(const ValueKey('contact-delete')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('contact-call-0')));
    await tester.pumpAndSettle();
    expect(dialed, ['17012345678']);

    await tester.tap(find.byKey(const ValueKey('contact-sms-0')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('thread-input')), findsOneWidget);
    expect(find.text('张三'), findsWidgets);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(ContactsPage), findsOneWidget);
    expect(find.byKey(const ValueKey('contact-sms-0')), findsOneWidget);

    // Expanding another contact collapses the first one.
    await tester.tap(find.byKey(const ValueKey('contact-row-2')));
    await tester.pumpAndSettle();
    expect(find.text('13800138000'), findsNothing);
    expect(find.text('13900139000'), findsOneWidget);
    expect(find.byKey(const ValueKey('contact-call-0')), findsOneWidget);

    // Tapping the expanded row again collapses it.
    await tester.tap(find.byKey(const ValueKey('contact-row-2')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('contact-call-0')), findsNothing);
    expect(find.byKey(const ValueKey('contact-edit')), findsNothing);
    expect(find.text('13900139000'), findsOneWidget);
  });

  testWidgets('asks for contacts permission before listing', (tester) async {
    installMocks();
    addTearDown(resetMocks);
    sizeView(tester);
    readGranted = false;
    writeGranted = false;

    await tester.pumpWidget(localizedApp(const ContactsPage()));
    await tester.pumpAndSettle();
    expect(find.text('需要通讯录权限'), findsOneWidget);
    expect(find.text('张三'), findsNothing);
    expect(find.byKey(const ValueKey('contacts-add')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('contacts-permission-grant')));
    await tester.pumpAndSettle();
    expect(permissionKinds, ['read']);
    expect(find.text('张三'), findsOneWidget);
    expect(find.byKey(const ValueKey('contacts-add')), findsOneWidget);
  });

  testWidgets('从短信按姓名选联系人，确认后追加号码并保留已有电话', (tester) async {
    installMocks();
    addTearDown(resetMocks);
    sizeView(tester);
    tester.view.physicalSize = const Size(360, 800);
    readGranted = false;
    writeGranted = false;
    contacts[1]!['phones'] = ['17012345678', '010-12345678,9'];
    await tester.pumpWidget(localizedApp(const Text('会话')));
    final saved = showAddToExistingContact(
      tester.element(find.text('会话')),
      ' 13600000000 ',
    );
    await tester.pumpAndSettle();
    expect(find.text('更新已有联系人'), findsOneWidget);
    expect(find.text('张三'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('contacts-permission-grant')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('contacts-add')), findsNothing);
    await tester.enterText(find.byKey(const ValueKey('contacts-search')), '张');
    await tester.pumpAndSettle();
    expect(find.text('李四'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('contact-row-1')));
    await tester.pumpAndSettle();
    expect(find.byType(ContactEditPage), findsOneWidget);
    expect(find.text('13600000000'), findsOneWidget);
    expect(saveCalls, 0);
    expect(permissionKinds, ['read']);

    await tester.tap(find.byKey(const ValueKey('contact-save')));
    await tester.pumpAndSettle();
    expect(find.byType(ContactsPage), findsNothing);
    expect(await saved, isTrue);
    expect(permissionKinds, ['read', 'write']);
    expect(saveCalls, 1);
    expect(contacts[1], {
      'id': 1,
      'name': '张三',
      'phones': ['17012345678', '010-12345678,9', '13600000000'],
    });
    expect(contacts.length, 2);
  });

  testWidgets('更新已有联系人时忽略区号和空格造成的重复，取消不写入', (tester) async {
    installMocks();
    addTearDown(resetMocks);
    sizeView(tester);
    await tester.pumpWidget(localizedApp(const Text('会话')));
    final saved = showAddToExistingContact(
      tester.element(find.text('会话')),
      '+86 138 0013 8000',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('contact-row-1')));
    await tester.pumpAndSettle();
    expect(find.text('13800138000'), findsOneWidget);
    expect(find.byKey(const ValueKey('contact-phone-input-2')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('contact-cancel')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('contacts-back')));
    await tester.pumpAndSettle();
    expect(await saved, isFalse);
    expect(saveCalls, 0);
    expect(permissionKinds, isEmpty);
  });

  testWidgets('creates, edits and deletes contacts', (tester) async {
    installMocks();
    addTearDown(resetMocks);
    sizeView(tester);
    writeGranted = false;

    await tester.pumpWidget(localizedApp(const ContactsPage()));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('contacts-add')));
    await tester.pumpAndSettle();
    expect(find.text('新建联系人'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('contact-save')));
    await tester.pumpAndSettle();
    expect(find.text('请输入姓名。'), findsOneWidget);
    expect(saveCalls, 0);

    await tester.enterText(
      find.byKey(const ValueKey('contact-name-input')),
      '王五',
    );
    await tester.enterText(
      find.byKey(const ValueKey('contact-phone-input-0')),
      '13900139000',
    );
    await tester.tap(find.byKey(const ValueKey('contact-add-phone')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('contact-phone-input-1')),
      '010-12345678',
    );
    await tester.tap(find.byKey(const ValueKey('contact-save')));
    await tester.pumpAndSettle();
    expect(permissionKinds, contains('write'));
    expect(saveCalls, 1);
    expect(contacts[3], {
      'id': 3,
      'name': '王五',
      'phones': ['13900139000', '010-12345678'],
    });
    expect(find.byType(ContactsPage), findsOneWidget);
    expect(find.text('王五'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('contact-row-3')));
    await tester.pumpAndSettle();
    expect(find.text('王五'), findsOneWidget);
    expect(find.text('010-12345678'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('contact-edit')));
    await tester.pumpAndSettle();
    expect(find.text('编辑联系人'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(ContactEditPage),
        matching: find.text('王五'),
      ),
      findsOneWidget,
    );
    await tester.enterText(
      find.byKey(const ValueKey('contact-name-input')),
      '王六',
    );
    await tester.tap(find.byKey(const ValueKey('contact-phone-remove-1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('contact-phone-input-1')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('contact-save')));
    await tester.pumpAndSettle();
    expect(saveCalls, 2);
    expect(contacts[3]?['name'], '王六');
    expect(contacts[3]?['phones'], ['13900139000']);
    expect(find.byType(ContactsPage), findsOneWidget);
    expect(find.text('王六'), findsOneWidget);
    expect(find.text('010-12345678'), findsNothing);
    expect(find.byKey(const ValueKey('contact-call-0')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('contact-delete')));
    await tester.pumpAndSettle();
    expect(find.text('删除联系人'), findsOneWidget);
    expect(find.text('确定删除「王六」吗？'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('contact-delete-confirm')));
    await tester.pumpAndSettle();
    expect(deletedIds, [3]);
    expect(find.byType(ContactsPage), findsOneWidget);
    expect(find.text('王六'), findsNothing);
    expect(find.byKey(const ValueKey('contact-edit')), findsNothing);
  });

  testWidgets('opens an insert contact intent with prefilled details', (
    tester,
  ) async {
    installMocks();
    addTearDown(resetMocks);
    sizeView(tester);
    pendingContact = {'kind': 'insert', 'name': '赵六', 'phone': '13700137000'};

    await tester.pumpWidget(localizedApp(const PhoneSmsPage()));
    await tester.pumpAndSettle();
    expect(find.byType(ContactEditPage), findsOneWidget);
    expect(find.text('新建联系人'), findsOneWidget);
    expect(find.text('赵六'), findsOneWidget);
    expect(find.text('13700137000'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('contact-save')));
    await tester.pumpAndSettle();
    expect(saveCalls, 1);
    expect(contacts[3], {
      'id': 3,
      'name': '赵六',
      'phones': ['13700137000'],
    });
    expect(find.byType(ContactEditPage), findsNothing);
  });

  testWidgets('expands a contact from a pending view intent', (tester) async {
    installMocks();
    addTearDown(resetMocks);
    sizeView(tester);
    pendingContact = {'kind': 'contact', 'id': 2};

    await tester.pumpWidget(localizedApp(const PhoneSmsPage()));
    await tester.pumpAndSettle();
    expect(find.byType(ContactsPage), findsOneWidget);
    expect(find.text('李四'), findsOneWidget);
    expect(find.text('13900139000'), findsOneWidget);
    expect(find.byKey(const ValueKey('contact-call-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('contact-edit')), findsOneWidget);
    expect(find.byKey(const ValueKey('contact-delete')), findsOneWidget);
  });
}
