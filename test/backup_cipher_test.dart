import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:intaroado/services/backup_cipher.dart';
import 'package:intaroado/services/backup_service.dart';
import 'package:intaroado/services/notes_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'backup_test.dart'
    show MemoryBackupStorage, mockBackupChannels, temporaryNotesStore;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(mockBackupChannels);
  const password = ' 长密码🎁保留空格 1234 ';
  final raw = utf8.encode('{"schemaVersion":1,"theme":{"mode":"dark"}}');

  setUp(() => SharedPreferences.setMockInitialValues({'themeMode': 'light'}));

  // 用全新 Android 36 ARM64 模拟器导出，固定 v1 的字节格式，不能随实现一起变化。
  test('兼容 Android 导出的 ITBAK v1 样本', () async {
    final bytes = base64Decode(
      'SVRCQUsBa5y/svXN0vbQ4Els/sIwuIlTQ8CJim3ja6Ee9PMTvXY+lOZki91C9K7nynQd'
      'n18cccJn6cMm0Zx+VPG2XmRXCVBB7Gr55wBhi9MNObps+H6gfAbRFJYbv3et5lsamC4H'
      'nmKLYRr9wDGVNDWKbKRAuAHfqtClLV9MIwKYeZDggoOy3SRgFZPmrcJsoAPzVng23V1z'
      'jMhmPodoygLS9O2Igue3+wKl+1HB/GNt7aDbL/ttjI1i+4aJ+cigq5zzt2l8GoHz9Bb4'
      '8hbgnFtayrlbmac8rOqn2YmxvYGTOPMx7kERtDeiR5dCT5oOi55CYg/Pa4DG4N3dSDef'
      'Hl3/5AG0pJjZ3LAegj63n6pB1TFEmEcjQ89tnNcxJK9ol1eX3AHaCC3e4dq09TXbVol5'
      'YgmOPSVPBXOn07jlpX2NjqdLDYtsoo2V6fP6VQxIuIMyCVEYptr938pu8RQEMoUygNNW'
      '5DWn6D3y4FqluHyJ+PoynawO46lFiWAkpCHFVSdKU7vb7+HMHIo7OzKYjfcm5+gUT5B5'
      'KWxyw0NtZrGLXrBrXbUQHCE0Zft6CNTtCfOPIM+v6pVErtS5n3L34rh6nUr+B5QGufSA'
      'h84LlfJhL0wSdBKFfy7E1ZvvuJBmdOHqpzSmtKFJKvo9q/FgcBXGw6gEHi19U4YzWKuJ'
      'I2o=',
    );
    final json = await BackupCipher.decrypt(bytes, 'MyTest0928');
    final backup = BackupData.decode(utf8.decode(json))!;
    expect(backup.notes.single.body, 'SecretNote76');
    expect(backup.contacts, isEmpty);
  });

  test('相同口令每次加密产生独立密文，跨实例可恢复原始 UTF-8 内容', () async {
    final bytes = utf8.encode('私密内容👋' * 12000);
    final first = await BackupCipher.encrypt(bytes, password);
    final second = await BackupCipher.encrypt(bytes, password);
    expect(BackupCipher.isEncrypted(first), isTrue);
    expect(first, isNot(equals(second)));
    expect(first.length, lessThan(bytes.length));
    expect(await BackupCipher.decrypt(first, password), bytes);
    expect(await BackupCipher.decrypt(second, password), bytes);
  });

  test('默认无密码不可导出明文，旧备份可加密另存且不修改内容或设置', () async {
    final storage = MemoryBackupStorage();
    final service = BackupService(
      storage: storage,
      notesStore: temporaryNotesStore(),
    );
    expect(await service.security.enabled, isTrue);
    await expectLater(
      service.exportBackup(),
      throwsA(isA<BackupPasswordRequired>()),
    );
    expect(storage.files, isEmpty);
    final old = await storage.write('backup-20261201-090000.json', raw);
    final copy = await service.encryptCopy(old, password: password);
    expect(copy.name, matches(r'^backup-\d{8}-\d{6}\.itbak$'));
    expect(copy.label, isNot(copy.name));
    expect(await storage.read(old), raw);
    expect(await BackupCipher.decrypt(await storage.read(copy), password), raw);
    expect(
      (await SharedPreferences.getInstance()).getString('themeMode'),
      'light',
    );
    final other = BackupService(
      storage: MemoryBackupStorage(),
      notesStore: temporaryNotesStore(),
    );
    await other.restore(
      copy,
      source: await storage.read(copy),
      password: password,
    );
    expect(
      (await SharedPreferences.getInstance()).getString('themeMode'),
      'dark',
    );
  });

  test('错误密码、损坏、截断、错误扩展名的文件均不触发恢复', () async {
    final storage = MemoryBackupStorage();
    final notes = temporaryNotesStore();
    final original = QuickNote.draft().copyWith(title: '未修改');
    await notes.save(original);
    final service = BackupService(storage: storage, notesStore: notes);
    final data = BackupData(
      theme: const BackupTheme(mode: 'dark'),
      notes: [original.copyWith(title: '备份内容')],
    );
    final encoded = utf8.encode(jsonEncode(data.toJson()));
    final bytes = await BackupCipher.encrypt(encoded, password);
    final record = await storage.write('backup-20261201-080000.itbak', bytes);
    await expectLater(
      service.restore(record, password: password.trim()),
      throwsA(isA<BackupAuthenticationException>()),
    );
    for (final offset in [6, 22, 46, bytes.length - 1]) {
      final changed = Uint8List.fromList(bytes);
      changed[offset] ^= 1;
      await expectLater(
        service.restore(record, source: changed, password: password),
        throwsA(isA<BackupAuthenticationException>()),
      );
    }
    for (final invalid in [
      encoded,
      Uint8List.sublistView(bytes, 0, 20),
      Uint8List.fromList(bytes)..[5] = 99,
    ]) {
      await expectLater(
        service.restore(record, source: invalid, password: password),
        throwsFormatException,
      );
    }
    expect(notes.find(original.id)!.title, '未修改');
    expect(
      (await SharedPreferences.getInstance()).getString('themeMode'),
      'light',
    );
  });

  test('旧备份的阅读设置不能修改加密开关或云端配置', () async {
    final storage = MemoryBackupStorage();
    final old = await storage.write(
      'backup-20261201-090000.json',
      utf8.encode(
        '{"schemaVersion":1,"novel":{"settings":{"backup_encryption_enabled":false,"cloud_server_url":"x"}}}',
      ),
    );
    final service = BackupService(
      storage: storage,
      notesStore: temporaryNotesStore(),
    );
    await service.restore(old);
    expect(await service.security.enabled, isTrue);
    expect(
      (await SharedPreferences.getInstance()).getString('cloud_server_url'),
      isNull,
    );
  });
}
