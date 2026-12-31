import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intaroado/pages/language_provider.dart';
import 'package:intaroado/pages/theme_provider.dart';
import 'package:intaroado/services/backup_service.dart';
import 'package:intaroado/services/notes_store.dart';
import 'package:intaroado/services/splash_blessings.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'mine_test.dart' as mine;

NotesStore temporaryNotesStore() {
  final dir = Directory.systemTemp.createTempSync('backup-notes-test-');
  addTearDown(() => dir.deleteSync(recursive: true));
  final notes = NotesStore(directory: dir);
  addTearDown(notes.dispose);
  return notes;
}

// 便签的文件读写来自真实事件循环，pumpAndSettle 只等待界面动画。
Future<void> pumpBackupUntil(WidgetTester tester, bool Function() done) async {
  for (var i = 0; i < 500 && !done(); i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 40));
  }
  await tester.pumpAndSettle();
}

Future<void> openBackupMenu(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('settings-backup-entry')));
  await tester.pumpAndSettle();
}

class MemoryBackupStorage implements BackupStorage {
  final Map<String, Uint8List> files = {};

  @override
  Future<List<BackupRecord>> list() async {
    final records =
        files.keys
            .map((name) => BackupRecord(name: name, savedAt: DateTime.now()))
            .toList()
          ..sort((a, b) => b.name.compareTo(a.name));
    return records;
  }

  @override
  Future<Uint8List> read(BackupRecord record) async {
    final bytes = files[record.name];
    if (bytes == null) throw StateError('missing ${record.name}');
    return bytes;
  }

  @override
  Future<BackupRecord> write(String name, Uint8List bytes) async {
    files[name] = bytes;
    return BackupRecord(name: name, savedAt: DateTime.now());
  }

  @override
  Future<void> delete(BackupRecord record) async {
    files.remove(record.name);
  }
}

void _mockChannel(
  MethodChannel channel,
  Future<dynamic> Function(MethodCall call)? handler,
) {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(channel, handler);
}

void mockBackupChannels() {
  const callBlocker = MethodChannel('intaroado/call_blocker');
  _mockChannel(callBlocker, (call) async {
    const state = <String, Object?>{
      'enabled': true,
      'prefixes': ['400'],
      'exactNumbers': ['10016'],
      'whitelist': ['13800000000'],
      'citiesMobile': ['beijing'],
      'citiesLandline': ['010'],
      'keywords': ['抽奖'],
    };
    return state;
  });
  const network = MethodChannel('intaroado/network_control');
  _mockChannel(network, (call) async {
    if (call.method == 'getStatus') {
      return <String, Object?>{
        'installed': ['com.a', 'com.b'],
        'wifi': ['com.a'],
        'mobile': ['com.b'],
      };
    }
    return null;
  });
  const contacts = MethodChannel('intaroado/contacts');
  _mockChannel(contacts, (call) async {
    if (call.method == 'listContacts') {
      return [
        {
          'id': 1,
          'name': '张三',
          'phones': ['13800000000'],
        },
      ];
    }
    if (call.method == 'saveContact') {
      return {
        'id': 2,
        'name': '张三',
        'phones': ['13800000000'],
      };
    }
    return null;
  });
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await SplashBlessings.load();
  });

  setUp(mockBackupChannels);
  tearDown(() {
    const callBlocker = MethodChannel('intaroado/call_blocker');
    const network = MethodChannel('intaroado/network_control');
    const contacts = MethodChannel('intaroado/contacts');
    _mockChannel(callBlocker, null);
    _mockChannel(network, null);
    _mockChannel(contacts, null);
  });

  group('备份数据编解码', () {
    test('完整数据往返一致', () {
      final data = BackupData(
        exportedAt: '2026-12-24T16:30:00',
        theme: const BackupTheme(
          mode: 'dark',
          dayThemeId: 'spring',
          nightThemeId: 'night',
        ),
        language: const BackupLanguage(languageCode: 'en'),
        callBlocker: const BackupCallBlocker(
          enabled: true,
          prefixes: ['400'],
          exactNumbers: ['12345'],
          whitelist: ['13800000000'],
          citiesMobile: ['beijing'],
          citiesLandline: ['010'],
          keywords: ['抽奖'],
        ),
        networkControl: const BackupNetworkControl(
          wifi: ['com.a'],
          mobile: ['com.b'],
        ),
        novel: const BackupNovel(settings: {'novel_reader_font_size': 22.0}),
        contacts: const [
          BackupContact(name: '张三', phones: ['13800000000']),
        ],
      );

      final decoded = BackupData.decode(jsonEncode(data.toJson()));
      expect(decoded, isNotNull);
      expect(decoded!.theme.mode, 'dark');
      expect(decoded.theme.dayThemeId, 'spring');
      expect(decoded.language.languageCode, 'en');
      expect(decoded.callBlocker.enabled, isTrue);
      expect(decoded.callBlocker.keywords, ['抽奖']);
      expect(decoded.networkControl.wifi, ['com.a']);
      expect(decoded.novel.settings['novel_reader_font_size'], 22.0);
      expect(decoded.novel.toJson().keys, ['settings']);
      expect(decoded.contacts.single.phones, ['13800000000']);
    });

    test('非法内容与未知版本被拒绝', () {
      expect(BackupData.decode('not json'), isNull);
      expect(BackupData.decode('[]'), isNull);
      expect(BackupData.decode('{"schemaVersion": 99}'), isNull);
    });
  });

  group('备份记录', () {
    test('按文件名时间戳识别最新记录与展示时间', () {
      final older = BackupRecord(name: 'backup-20261220-090000.json');
      final newer = BackupRecord(name: 'backup-20261224-163000.json');
      expect(older.label, '2026-12-20 09:00');
      expect(newer.label, '2026-12-24 16:30');
      expect(newer.name.compareTo(older.name), greaterThan(0));
      expect(BackupRecord(name: 'other.json').label, 'other.json');
    });
  });

  group('备份服务', () {
    test('导出后恢复主题、语言与小说设置', () async {
      SharedPreferences.setMockInitialValues({
        'themeMode': 'dark',
        'dayThemeId': 'spring',
        'nightThemeId': 'night',
        'languageCode': 'en',
        'novel_reader_font_size': 22.0,
        'novel_reader_first_line_indent': false,
        'novel_last_read_book_id': 'file:/novels/a.txt',
        'novel_progress_file:/novels/a.txt': '{"chapter": 3}',
      });
      final prefs = await SharedPreferences.getInstance();
      final storage = MemoryBackupStorage();
      final service = BackupService(
        storage: storage,
        preferences: prefs,
        notesStore: temporaryNotesStore(),
      );

      await service.security.setEnabled(false);
      final record = await service.exportBackup();
      expect(record.name, matches(r'^backup-\d{8}-\d{6}\.json$'));
      expect((await service.latestRecord())?.name, record.name);
      expect(storage.files, hasLength(1));
      final exported = jsonDecode(
        utf8.decode(storage.files[record.name]!),
      ) as Map<String, dynamic>;
      expect((exported['novel'] as Map).keys, ['settings']);

      await prefs.setString('themeMode', 'light');
      await prefs.setString('languageCode', 'zh');
      await prefs.setDouble('novel_reader_font_size', 18.0);
      await prefs.setString('novel_last_read_book_id', 'file:/novels/b.txt');
      final themeProvider = ThemeProvider(prefs);
      final languageProvider = LanguageProvider(prefs);

      final result = await service.restore(
        record,
        themeProvider: themeProvider,
        languageProvider: languageProvider,
      );
      expect(result.hasWarnings, isFalse);
      expect(prefs.getString('themeMode'), 'dark');
      expect(prefs.getString('languageCode'), 'en');
      expect(prefs.getDouble('novel_reader_font_size'), 22.0);
      expect(prefs.getBool('novel_reader_first_line_indent'), isFalse);
      expect(prefs.getString('novel_last_read_book_id'), 'file:/novels/b.txt');
      expect(themeProvider.mode, ThemeMode.dark);
      expect(languageProvider.locale.languageCode, 'en');
    });
  });

  group('设置抽屉导入导出', () {
    testWidgets('四项备份功能集中在二级菜单，返回和重新打开抽屉时显示一级菜单', (tester) async {
      await mine.pumpMine(
        tester,
        now: DateTime(2026, 12, 24),
        backupService: BackupService(storage: MemoryBackupStorage()),
      );
      final settings = find.byKey(const ValueKey('mine-settings'));
      final backupMenu = find.byKey(const ValueKey('settings-backup-entry'));
      final back = find.byKey(const ValueKey('backup-drawer-back'));
      const entries = [
        'settings-security-entry',
        'settings-export-entry',
        'settings-import-entry',
        'settings-cloud-entry',
      ];

      void expectMainMenu() {
        expect(backupMenu, findsOneWidget);
        expect(find.text('备份与恢复'), findsOneWidget);
        expect(back, findsNothing);
        for (final key in entries) {
          expect(find.byKey(ValueKey(key)), findsNothing);
        }
      }

      await tester.tap(settings);
      await tester.pumpAndSettle();
      expectMainMenu();
      await openBackupMenu(tester);
      expect(backupMenu, findsNothing);
      expect(back, findsOneWidget);
      for (final key in entries) {
        expect(find.byKey(ValueKey(key)), findsOneWidget);
      }

      await tester.tap(back);
      await tester.pumpAndSettle();
      expectMainMenu();
      await openBackupMenu(tester);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expectMainMenu();
      await openBackupMenu(tester);
      await tester.tapAt(const Offset(8, 80));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('mine-settings-drawer')), findsNothing);
      await tester.tap(settings);
      await tester.pumpAndSettle();
      expectMainMenu();
      await openBackupMenu(tester);
      await tester.tap(find.byKey(const ValueKey('settings-drawer-close')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('mine-settings-drawer')), findsNothing);
      expect(Navigator.of(tester.element(settings)).canPop(), isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('英文窄屏下可以进入备份菜单并显示导入导出', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await mine.pumpMine(
        tester,
        now: DateTime(2026, 12, 24),
        locale: const Locale('en'),
        size: const Size(320, 640),
        backupService: BackupService(storage: MemoryBackupStorage()),
      );
      final settings = find.byKey(const ValueKey('mine-settings'));
      await tester.ensureVisible(settings);
      await tester.pumpAndSettle();
      await tester.tap(settings);
      await tester.pumpAndSettle();
      expect(find.text('Backup & restore'), findsOneWidget);
      await openBackupMenu(tester);
      expect(find.text('Export'), findsOneWidget);
      expect(find.text('Import'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('入口和备份菜单显示最新保存记录并可导出新记录', (tester) async {
      final storage = MemoryBackupStorage();
      storage.files['backup-20261220-090000.json'] = Uint8List.fromList(
        utf8.encode(jsonEncode(const BackupData().toJson())),
      );
      storage.files['backup-20261222-103000.json'] = Uint8List.fromList(
        utf8.encode(jsonEncode(const BackupData().toJson())),
      );
      final notes = temporaryNotesStore();
      await tester.runAsync(
        () => notes.save(QuickNote.draft().copyWith(title: '导出测试')),
      );
      final service = BackupService(storage: storage, notesStore: notes);

      SharedPreferences.setMockInitialValues({});
      await mine.pumpMine(
        tester,
        now: DateTime(2026, 12, 24, 20, 30),
        backupService: service,
      );
      await service.security.setEnabled(false);
      await tester.tap(find.byKey(const ValueKey('mine-settings')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      final drawer = find.byKey(const ValueKey('mine-settings-drawer'));
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('settings-backup-entry')),
          matching: find.text('最近：2026-12-22 10:30'),
        ),
        findsOneWidget,
      );
      await openBackupMenu(tester);
      expect(
        find.descendant(of: drawer, matching: find.text('导出')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: drawer, matching: find.text('导入')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: drawer, matching: find.text('最近：2026-12-22 10:30')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('settings-export-entry')));
      await pumpBackupUntil(tester, () => storage.files.length == 3);
      expect(storage.files, hasLength(3));
      final newName = storage.files.keys.firstWhere(
        (name) =>
            name != 'backup-20261220-090000.json' &&
            name != 'backup-20261222-103000.json',
      );
      final newLabel = BackupRecord(name: newName).label;
      final exported = BackupData.decode(utf8.decode(storage.files[newName]!))!;
      expect(exported.notes.single.title, '导出测试');

      await tester.tap(find.byKey(const ValueKey('mine-settings')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('最近：$newLabel'), findsOneWidget);
      await openBackupMenu(tester);
      expect(find.text('最近：$newLabel'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('settings-import-entry')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('选择一条保存记录进行恢复'), findsOneWidget);
      expect(find.text('最新'), findsOneWidget);
      expect(find.text(newLabel), findsOneWidget);
      expect(find.text('2026-12-20 09:00'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('首次导出、换密码、旧密码重试并还原，未勾选时保持新密码', (tester) async {
      const channel = MethodChannel('intaroado/backup');
      String? devicePassword;
      _mockChannel(channel, (call) async {
        switch (call.method) {
          case 'getBackupPassword':
            return devicePassword;
          case 'setBackupPassword':
            devicePassword = call.arguments['password'] as String;
          case 'clearBackupPassword':
            devicePassword = null;
        }
        return null;
      });
      addTearDown(() => _mockChannel(channel, null));
      final storage = MemoryBackupStorage();
      final store = temporaryNotesStore();
      final original = QuickNote.draft().copyWith(body: '加密前的正文');
      await tester.runAsync(() => store.save(original));
      final service = BackupService(storage: storage, notesStore: store);
      await mine.pumpMine(
        tester,
        now: DateTime(2026, 12, 24),
        backupService: service,
      );
      Finder key(String value) => find.byKey(ValueKey(value));
      Future<void> tap(String value) async {
        await tester.tap(key(value));
        await tester.pumpAndSettle();
      }

      Future<void> setPassword(String value) async {
        await tester.enterText(key('backup-password'), value);
        await tester.enterText(key('backup-password-confirm'), value);
        await tap('backup-password-submit');
      }

      await tap('mine-settings');
      await openBackupMenu(tester);
      await tap('settings-export-entry');
      await setPassword('OriginalPassword');
      await pumpBackupUntil(tester, () => devicePassword != null);
      expect(devicePassword, 'OriginalPassword');
      final name = storage.files.keys.single;
      expect(name, endsWith('.itbak'));
      await tester.runAsync(() => store.save(original.copyWith(body: '新内容')));
      await tester.pump();
      await tap('mine-settings');
      await openBackupMenu(tester);
      await tap('settings-security-entry');
      await tap('backup-security-change');
      await setPassword('NewPassword1');
      expect(devicePassword, 'NewPassword1');
      await tap('settings-import-entry');
      await tap('backup-record-$name');
      await tap('backup-import-confirm');
      await pumpBackupUntil(
        tester,
        () => key('backup-password').evaluate().isNotEmpty,
      );
      expect(find.text('密码错误或备份文件已损坏，请重试。'), findsOneWidget);
      expect(store.find(original.id)?.body, '新内容');
      await tester.enterText(key('backup-password'), 'OriginalPassword');
      await tap('backup-password-submit');
      await pumpBackupUntil(
        tester,
        () => store.find(original.id)?.body == '加密前的正文',
      );
      expect(find.text('加密前的正文'), findsOneWidget);
      expect(devicePassword, 'NewPassword1');
      expect(tester.takeException(), isNull);
    });

    testWidgets('设置恢复后个人页立即更新便签和计数，保留本地新增的便签', (tester) async {
      final storage = MemoryBackupStorage();
      final notes = temporaryNotesStore();
      await tester.runAsync(
        () => notes.save(QuickNote.draft().copyWith(title: '本地新增')),
      );
      final data = BackupData(
        notes: [
          QuickNote.draft().copyWith(title: '备份便签', pinned: true),
          QuickNote.draft().copyWith(title: '已归档便签', archived: true),
        ],
      );
      const name = 'backup-20261220-090000.json';
      storage.files[name] = utf8.encode(jsonEncode(data.toJson()));
      await mine.pumpMine(
        tester,
        now: DateTime(2026, 12, 24, 20, 30),
        backupService: BackupService(storage: storage, notesStore: notes),
      );
      await tester.pumpAndSettle();
      expect(find.text('1 条'), findsOneWidget);
      for (final key in [
        'mine-settings',
        'settings-backup-entry',
        'settings-import-entry',
        'backup-record-$name',
        'backup-import-confirm',
      ]) {
        await tester.tap(find.byKey(ValueKey(key)));
        await tester.pumpAndSettle();
      }
      await pumpBackupUntil(
        tester,
        () => find.text('备份便签').evaluate().isNotEmpty,
      );
      expect(find.text('已恢复备份'), findsOneWidget);
      expect(find.text('2 条'), findsOneWidget);
      expect(find.text('已归档便签'), findsNothing);
      expect(
        tester.getTopLeft(find.text('备份便签')).dy,
        lessThan(tester.getTopLeft(find.text('本地新增')).dy),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('左滑记录显示删除图标并可点击删除', (tester) async {
      final storage = MemoryBackupStorage();
      storage.files['backup-20261220-090000.json'] = Uint8List.fromList(
        utf8.encode(jsonEncode(const BackupData().toJson())),
      );
      storage.files['backup-20261222-103000.json'] = Uint8List.fromList(
        utf8.encode(jsonEncode(const BackupData().toJson())),
      );
      final service = BackupService(storage: storage);
      SharedPreferences.setMockInitialValues({});
      await mine.pumpMine(
        tester,
        now: DateTime(2026, 12, 24, 20, 30),
        backupService: service,
      );
      await tester.tap(find.byKey(const ValueKey('mine-settings')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await openBackupMenu(tester);
      await tester.tap(find.byKey(const ValueKey('settings-import-entry')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('2026-12-22 10:30'), findsOneWidget);

      final target = find.byKey(
        const ValueKey('backup-record-backup-20261222-103000.json'),
      );
      await tester.drag(target, const Offset(-80, 0));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('backup-delete-backup-20261222-103000.json')),
      );
      await tester.pumpAndSettle();

      expect(storage.files.keys, ['backup-20261220-090000.json']);
      expect(find.text('2026-12-22 10:30'), findsNothing);
      expect(find.text('2026-12-20 09:00'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('无保存记录时入口和备份菜单显示暂无保存记录', (tester) async {
      final service = BackupService(storage: MemoryBackupStorage());
      SharedPreferences.setMockInitialValues({});
      await mine.pumpMine(
        tester,
        now: DateTime(2026, 12, 24, 20, 30),
        backupService: service,
      );
      await tester.tap(find.byKey(const ValueKey('mine-settings')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('暂无保存记录'), findsOneWidget);
      await openBackupMenu(tester);
      expect(find.text('暂无保存记录'), findsOneWidget);
    });
  });
}
