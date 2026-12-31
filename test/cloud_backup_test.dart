import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intaroado/l10n/app_localizations.dart';
import 'package:intaroado/pages/language_provider.dart';
import 'package:intaroado/pages/mine_page.dart';
import 'package:intaroado/pages/theme_provider.dart';
import 'package:intaroado/services/app_theme.dart';
import 'package:intaroado/services/backup_cipher.dart';
import 'package:intaroado/services/backup_service.dart';
import 'package:intaroado/services/cloud_backup_service.dart';
import 'package:intaroado/services/notes_store.dart';
import 'package:intaroado/services/splash_blessings.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'backup_test.dart'
    show openBackupMenu, pumpBackupUntil, temporaryNotesStore;

class FakeWebDavClient implements WebDavClient {
  FakeWebDavClient(this.files);

  final Map<String, Uint8List> files;
  final List<String> calls = [];
  String? putContentType;
  bool failPut = false;

  @override
  Future<WebDavResponse> request(
    String method,
    Uri url, {
    Map<String, String>? headers,
    Uint8List? body,
  }) async {
    calls.add('$method ${url.path}');
    final name = url.pathSegments.lastWhere(
      (s) => s.isNotEmpty,
      orElse: () => '',
    );
    if (method == 'MKCOL') {
      return WebDavResponse(
        statusCode: files.isEmpty ? 201 : 405,
        bytes: Uint8List(0),
        text: '',
      );
    }
    if (method == 'PROPFIND') {
      final entries = files.keys.map((path) {
        final fileName = path.split('/').last;
        return '<d:response><d:href>/dav/inTaroAdo/$fileName</d:href></d:response>';
      }).join();
      return WebDavResponse(
        statusCode: 207,
        bytes: Uint8List(0),
        text: '<?xml version="1.0"?><d:multistatus>$entries</d:multistatus>',
      );
    }
    if (method == 'PUT') {
      putContentType = headers?['Content-Type'];
      if (failPut) {
        return WebDavResponse(statusCode: 503, bytes: Uint8List(0), text: '');
      }
      files['/dav/inTaroAdo/$name'] = body ?? Uint8List(0);
      return WebDavResponse(statusCode: 201, bytes: Uint8List(0), text: '');
    }
    if (method == 'GET') {
      final bytes = files['/dav/inTaroAdo/$name'];
      if (bytes == null) {
        return WebDavResponse(statusCode: 404, bytes: Uint8List(0), text: '');
      }
      return WebDavResponse(statusCode: 200, bytes: bytes, text: '');
    }
    if (method == 'DELETE') {
      final key = '/dav/inTaroAdo/$name';
      if (!files.containsKey(key)) {
        return WebDavResponse(statusCode: 404, bytes: Uint8List(0), text: '');
      }
      files.remove(key);
      return WebDavResponse(statusCode: 204, bytes: Uint8List(0), text: '');
    }
    return WebDavResponse(statusCode: 405, bytes: Uint8List(0), text: '');
  }
}

class MemoryCredentialStore implements CloudCredentialStore {
  String? password;

  @override
  Future<String?> readPassword() async => password;

  @override
  Future<void> writePassword(String value) async => password = value;

  @override
  Future<void> clear() async => password = null;
}

class MemoryBackupStorage implements BackupStorage {
  final Map<String, Uint8List> files = {};

  @override
  Future<List<BackupRecord>> list() async =>
      files.keys.map((name) => BackupRecord(name: name)).toList()
        ..sort((a, b) => b.name.compareTo(a.name));

  @override
  Future<Uint8List> read(BackupRecord record) async {
    final bytes = files[record.name];
    if (bytes == null) throw StateError('missing ${record.name}');
    return bytes;
  }

  @override
  Future<BackupRecord> write(String name, Uint8List bytes) async {
    files[name] = bytes;
    return BackupRecord(name: name);
  }

  @override
  Future<void> delete(BackupRecord record) async {
    files.remove(record.name);
  }
}

void mockExportChannels() {
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const callBlocker = MethodChannel('intaroado/call_blocker');
  const network = MethodChannel('intaroado/network_control');
  const contacts = MethodChannel('intaroado/contacts');
  messenger.setMockMethodCallHandler(callBlocker, (call) async {
    return <String, Object?>{
      'enabled': false,
      'prefixes': <String>[],
      'exactNumbers': <String>[],
      'whitelist': <String>[],
      'citiesMobile': <String>[],
      'citiesLandline': <String>[],
      'keywords': <String>[],
    };
  });
  messenger.setMockMethodCallHandler(network, (call) async {
    if (call.method == 'getStatus') {
      return <String, Object?>{
        'installed': <String>[],
        'wifi': <String>[],
        'mobile': <String>[],
      };
    }
    return null;
  });
  messenger.setMockMethodCallHandler(contacts, (call) async {
    if (call.method == 'listContacts') return <Object?>[];
    return null;
  });
  addTearDown(() {
    messenger.setMockMethodCallHandler(callBlocker, null);
    messenger.setMockMethodCallHandler(network, null);
    messenger.setMockMethodCallHandler(contacts, null);
  });
}

void main() {
  const password = 'TestPass1234';
  const encryptedName = 'backup-20261224-163000.itbak';
  const legacyName = 'backup-20261220-090000.json';
  final plain = utf8.encode('{"schemaVersion":1}');
  late Uint8List encrypted;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await SplashBlessings.load();
    encrypted = await BackupCipher.encrypt(plain, password);
  });

  setUp(mockExportChannels);

  group('坚果云配置', () {
    test('URL 拼接与 Basic Auth 头正确', () {
      const config = CloudConfig(
        serverUrl: 'https://dav.jianguoyun.com/dav',
        username: 'user@example.com',
        appPassword: 'app-secret',
        remoteDir: 'inTaroAdo',
      );
      expect(
        config.directoryUri.toString(),
        'https://dav.jianguoyun.com/dav/inTaroAdo',
      );
      expect(
        config.fileUri('backup-20261224-163000.json').toString(),
        'https://dav.jianguoyun.com/dav/inTaroAdo/backup-20261224-163000.json',
      );
      expect(
        config.authHeader,
        'Basic ${base64Encode(utf8.encode('user@example.com:app-secret'))}',
      );
    });

    test('保存、读取与清除配置', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final credentials = MemoryCredentialStore();
      final cloud = CloudBackupService(
        preferences: prefs,
        credentialStore: credentials,
      );
      expect(await cloud.loadConfig(), isNull);

      await cloud.saveConfig(
        serverUrl: CloudBackupService.defaultServerUrl,
        username: 'me@example.com',
        appPassword: 'secret',
        remoteDir: 'inTaroAdo',
        autoUpload: true,
      );
      final loaded = await cloud.loadConfig();
      expect(loaded, isNotNull);
      expect(loaded!.username, 'me@example.com');
      expect(loaded.appPassword, 'secret');
      expect(loaded.autoUpload, isTrue);
      expect(loaded.serverUrl, CloudBackupService.defaultServerUrl);

      await cloud.clearConfig();
      expect(await cloud.loadConfig(), isNull);
      expect(credentials.password, isNull);
    });
  });

  group('WebDAV 操作', () {
    test('只上传加密备份，兼容历史明文的列表、下载和删除', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final client = FakeWebDavClient({});
      final cloud = CloudBackupService(
        preferences: prefs,
        credentialStore: MemoryCredentialStore(),
        client: client,
      );
      const config = CloudConfig(
        serverUrl: CloudBackupService.defaultServerUrl,
        username: 'me@example.com',
        appPassword: 'secret',
        remoteDir: 'inTaroAdo',
      );

      expect(await cloud.testConnection(config), isTrue);
      await cloud.upload(config, encryptedName, encrypted);
      expect(client.putContentType, 'application/octet-stream');
      client.files['/dav/inTaroAdo/$legacyName'] = plain;
      client.files['/dav/inTaroAdo/notes.txt'] = plain;

      final records = await cloud.list(config);
      expect(records.map((r) => r.name), [encryptedName, legacyName]);
      final downloaded = await cloud.download(config, records.first);
      expect(downloaded, encrypted);
      expect(await BackupCipher.decrypt(downloaded, password), plain);
      expect(await cloud.download(config, records.last), plain);
      await cloud.delete(config, records.last);
      expect(client.files, isNot(contains('/dav/inTaroAdo/$legacyName')));
    });

    test('手动上传拒绝明文、错误扩展名与伪装成加密备份的 JSON，不发送请求', () async {
      final client = FakeWebDavClient({});
      final cloud = CloudBackupService(client: client);
      const config = CloudConfig(
        serverUrl: CloudBackupService.defaultServerUrl,
        username: 'me@example.com',
        appPassword: 'secret',
        remoteDir: 'inTaroAdo',
      );
      for (final (name, bytes) in [
        (legacyName, plain),
        (legacyName, encrypted),
        (encryptedName, plain),
        ('other.itbak', encrypted),
      ]) {
        await expectLater(
          cloud.upload(config, name, bytes),
          throwsFormatException,
        );
      }
      expect(client.calls, isEmpty);
      expect(client.files, isEmpty);
    });
  });

  group('混合存储', () {
    test('自动上传与云端兜底读取', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final client = FakeWebDavClient({});
      final credentials = MemoryCredentialStore();
      final cloud = CloudBackupService(
        preferences: prefs,
        credentialStore: credentials,
        client: client,
      );
      final local = MemoryBackupStorage();
      final hybrid = HybridBackupStorage(local: local, cloud: cloud);
      await cloud.saveConfig(
        serverUrl: CloudBackupService.defaultServerUrl,
        username: 'me@example.com',
        appPassword: 'secret',
        remoteDir: 'inTaroAdo',
        autoUpload: true,
      );
      await hybrid.refreshCloudConfig();

      await hybrid.write(legacyName, plain);
      expect(local.files[legacyName], plain);
      expect(client.calls, isEmpty);
      expect(hybrid.lastUploadError, isNull);
      await hybrid.write(encryptedName, encrypted);
      expect(hybrid.lastUploadError, isNull);
      expect(client.files['/dav/inTaroAdo/$encryptedName'], encrypted);

      // 云端独有记录出现在合并列表中，并可从云端读取。
      await cloud.upload(
        hybrid.cloudConfig!,
        'backup-20261225-100000.itbak',
        encrypted,
      );
      final records = await hybrid.listRecords();
      expect(records.first.name, 'backup-20261225-100000.itbak');
      expect(await hybrid.read(records.first), encrypted);

      client.failPut = true;
      await hybrid.write('backup-20261226-100000.itbak', encrypted);
      expect(hybrid.lastUploadError, isNotNull);
      expect(local.files, contains('backup-20261226-100000.itbak'));
    });

    test('删除记录会同时清理本地与云端', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final client = FakeWebDavClient({});
      final cloud = CloudBackupService(
        preferences: prefs,
        credentialStore: MemoryCredentialStore(),
        client: client,
      );
      final local = MemoryBackupStorage();
      final hybrid = HybridBackupStorage(local: local, cloud: cloud);
      await cloud.saveConfig(
        serverUrl: CloudBackupService.defaultServerUrl,
        username: 'me@example.com',
        appPassword: 'secret',
        remoteDir: 'inTaroAdo',
        autoUpload: true,
      );
      await hybrid.refreshCloudConfig();
      await hybrid.write(encryptedName, encrypted);
      expect(local.files, contains(encryptedName));
      expect(client.files, contains('/dav/inTaroAdo/$encryptedName'));

      await hybrid.delete(const BackupRecord(name: encryptedName));
      expect(local.files, isEmpty);
      expect(client.files, isEmpty);
    });
  });

  group('设置抽屉坚果云入口', () {
    testWidgets('配置自动上传后导出会真正上传到云端', (tester) async {
      final notes = temporaryNotesStore();
      await tester.runAsync(
        () => notes.save(
          QuickNote.draft().copyWith(body: '云备份测试', trashed: true),
        ),
      );
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final client = FakeWebDavClient({});
      final cloud = CloudBackupService(
        preferences: prefs,
        credentialStore: MemoryCredentialStore(),
        client: client,
      );
      await cloud.saveConfig(
        serverUrl: CloudBackupService.defaultServerUrl,
        username: 'me@example.com',
        appPassword: 'secret',
        remoteDir: 'inTaroAdo',
        autoUpload: true,
      );

      final localFiles = <String, Uint8List>{};
      const backupChannel = MethodChannel('intaroado/backup');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(backupChannel, (call) async {
        final args = call.arguments is Map ? call.arguments as Map : null;
        if (call.method == 'getBackupPassword') return password;
        if (call.method == 'listBackups') {
          return localFiles.keys
              .map((name) => {'name': name, 'addedAt': 0})
              .toList();
        }
        if (call.method == 'writeBackup' && args != null) {
          final name = args['name'] as String;
          localFiles[name] = args['bytes'] as Uint8List;
          return {'name': name, 'addedAt': 0};
        }
        if (call.method == 'readBackup' && args != null) {
          return localFiles[args['name'] as String];
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(backupChannel, null),
      );

      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => LanguageProvider(prefs)),
            ChangeNotifierProvider(create: (_) => ThemeProvider(prefs)),
          ],
          child: MaterialApp(
            locale: const Locale('zh'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            theme: buildAppTheme(AppPalettes.festive),
            home: Scaffold(
              endDrawer: MineSettingsDrawer(
                cloudBackupService: cloud,
                notesStore: notes,
              ),
              body: Builder(
                builder: (context) => TextButton(
                  key: const ValueKey('open-settings'),
                  onPressed: () => Scaffold.of(context).openEndDrawer(),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('open-settings')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await openBackupMenu(tester);
      await tester.tap(find.byKey(const ValueKey('settings-export-entry')));
      await pumpBackupUntil(tester, () => client.files.isNotEmpty);

      expect(localFiles, hasLength(1));
      expect(localFiles.keys.single, endsWith('.itbak'));
      expect(
        client.files.keys.single,
        '/dav/inTaroAdo/${localFiles.keys.single}',
      );
      final uploaded = client.files.values.single;
      expect(BackupCipher.isEncrypted(uploaded), isTrue);
      expect(uploaded, localFiles.values.single);
      final decrypted = await tester.runAsync(
        () => BackupCipher.decrypt(uploaded, password),
      );
      final note = BackupData.decode(utf8.decode(decrypted!))!.notes.single;
      expect(note.body, '云备份测试');
      expect(note.trashed, isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('手动同步最新备份到坚果云', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final client = FakeWebDavClient({});
      final cloud = CloudBackupService(
        preferences: prefs,
        credentialStore: MemoryCredentialStore(),
        client: client,
      );
      await cloud.saveConfig(
        serverUrl: CloudBackupService.defaultServerUrl,
        username: 'me@example.com',
        appPassword: 'secret',
        remoteDir: 'inTaroAdo',
        autoUpload: false,
      );

      final localFiles = <String, Uint8List>{
        legacyName: plain,
        encryptedName: encrypted,
      };
      const backupChannel = MethodChannel('intaroado/backup');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(backupChannel, (call) async {
        final args = call.arguments is Map ? call.arguments as Map : null;
        if (call.method == 'listBackups') {
          return localFiles.keys
              .map((name) => {'name': name, 'addedAt': 0})
              .toList();
        }
        if (call.method == 'readBackup' && args != null) {
          return localFiles[args['name'] as String];
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(backupChannel, null),
      );

      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => LanguageProvider(prefs)),
            ChangeNotifierProvider(create: (_) => ThemeProvider(prefs)),
          ],
          child: MaterialApp(
            locale: const Locale('zh'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            theme: buildAppTheme(AppPalettes.festive),
            home: Scaffold(
              endDrawer: MineSettingsDrawer(cloudBackupService: cloud),
              body: Builder(
                builder: (context) => TextButton(
                  key: const ValueKey('open-settings'),
                  onPressed: () => Scaffold.of(context).openEndDrawer(),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('open-settings')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await openBackupMenu(tester);
      await tester.tap(find.byKey(const ValueKey('settings-cloud-entry')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.byKey(const ValueKey('cloud-sync-now')));
      await tester.pumpAndSettle();
      expect(client.files.keys.single, '/dav/inTaroAdo/$encryptedName');
      expect(client.files.values.single, encrypted);
      expect(tester.takeException(), isNull);
    });

    testWidgets('展示坚果云入口并可打开配置面板', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final cloud = CloudBackupService(
        preferences: prefs,
        credentialStore: MemoryCredentialStore(),
        client: FakeWebDavClient({}),
      );
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => LanguageProvider(prefs)),
            ChangeNotifierProvider(create: (_) => ThemeProvider(prefs)),
          ],
          child: MaterialApp(
            locale: const Locale('zh'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            theme: buildAppTheme(AppPalettes.festive),
            home: Scaffold(
              endDrawer: MineSettingsDrawer(cloudBackupService: cloud),
              body: Builder(
                builder: (context) => TextButton(
                  key: const ValueKey('open-settings'),
                  onPressed: () => Scaffold.of(context).openEndDrawer(),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('open-settings')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await openBackupMenu(tester);
      expect(
        find.byKey(const ValueKey('settings-cloud-entry')),
        findsOneWidget,
      );
      expect(find.text('未配置'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('settings-cloud-entry')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('坚果云'), findsWidgets);
      expect(find.byKey(const ValueKey('cloud-test')), findsOneWidget);
      expect(find.byKey(const ValueKey('cloud-save')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
