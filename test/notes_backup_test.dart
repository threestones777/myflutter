import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intaroado/services/backup_cipher.dart';
import 'package:intaroado/services/backup_service.dart';
import 'package:intaroado/services/notes_store.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import 'backup_test.dart' show MemoryBackupStorage, mockBackupChannels;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const password = '临时 🪶 test123';
  late Directory root;
  late MemoryBackupStorage storage;
  late NotesStore local;
  late BackupService service;

  NotesStore open(String name) {
    final store = NotesStore(directory: Directory(p.join(root.path, name)));
    addTearDown(store.dispose);
    return store;
  }

  Future<BackupRecord> fixture(Map<String, Object> data) => storage.write(
    'backup-20261224-163000.json',
    Uint8List.fromList(utf8.encode(jsonEncode(data))),
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues({'themeMode': 'light'});
    mockBackupChannels();
    root = await Directory.systemTemp.createTemp('intaroado-notes-backup-');
    addTearDown(() => root.delete(recursive: true));
    storage = MemoryBackupStorage();
    local = open('local');
    service = BackupService(storage: storage, notesStore: local);
  });

  tearDown(() {
    for (final name in ['call_blocker', 'network_control', 'contacts']) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(MethodChannel('intaroado/$name'), null);
    }
  });

  test('跨目录备份还原所有便签，保留正文、时间、模式、标签和所在分组', () async {
    final source = open('source');
    final notes = [
      QuickNote.draft().copyWith(
        title: '采购 🛒',
        body: '- [x] 苹果\n- [ ] 牛奶\n',
        mode: NoteMode.checklist,
        color: 5,
        pinned: true,
      ),
      for (var i = 0; i < 3; i++) QuickNote.draft().copyWith(body: '正文 $i'),
      QuickNote.draft().copyWith(
        body: '# 日记\n\n**保留格式**',
        mode: NoteMode.markdown,
        archived: true,
      ),
      QuickNote.draft().copyWith(title: '已删除', trashed: true),
    ];
    for (final note in notes) {
      await source.save(note);
    }
    final expected = notes.map((n) => source.find(n.id)!.toJson()).toList();
    // 模拟重启后尚未打开便签页面就导出。
    final backup = BackupService(storage: storage, notesStore: open('source'));
    final record = await backup.exportBackup(password: password);
    final raw = utf8.decode(
      await BackupCipher.decrypt(await storage.read(record), password),
    );
    expect(jsonDecode(raw)['notes'], unorderedEquals(expected));
    final data = BackupData.decode(raw)!;
    expect(data.notes.map((n) => n.toJson()), unorderedEquals(expected));

    final result = await service.restore(record, password: password);
    expect(result.hasWarnings, isFalse);
    expect(result.restoredNotes, notes.length);
    expect(local.activeCount, 4);
    expect(local.recent.first.id, notes.first.id);
    expect(local.list(folder: NoteFolder.archived).single.id, notes[4].id);
    expect(local.list(folder: NoteFolder.trash).single.id, notes.last.id);
    final reopened = open('local');
    await reopened.load();
    expect(notes.map((n) => reopened.find(n.id)?.toJson()), expected);
  });

  test('同 ID 恢复备份时的旧版本，重复导入不新增，其他本地便签不受影响', () async {
    final note = QuickNote.draft().copyWith(body: '原文', pinned: true);
    await local.save(note);
    final original = local.find(note.id)!;
    final record = await service.exportBackup(password: password);
    await local.save(note.copyWith(body: '修改后', pinned: false, trashed: true));
    await local.save(QuickNote.draft().copyWith(body: '本地新增'));
    final other = local.list().single;

    final result = await service.restore(record, password: password);
    expect(result.restoredNotes, 1);
    expect(local.find(note.id)?.toJson(), original.toJson());
    await service.restore(record, password: password);
    final reopened = open('local');
    await reopened.load();
    expect(reopened.list().map((n) => n.toJson()), [
      original.toJson(),
      other.toJson(),
    ]);
    expect(reopened.list(folder: NoteFolder.trash), isEmpty);
  });

  test('导入没有 notes 的旧版 v1 备份时仍恢复设置并保留现有便签', () async {
    await local.save(QuickNote.draft().copyWith(body: '保留'));
    final before = local.list().single.toJson();
    final record = await fixture({
      'schemaVersion': 1,
      'theme': {'mode': 'dark'},
    });
    final result = await service.restore(record);
    expect(result.restoredNotes, 0);
    expect(result.hasWarnings, isFalse);
    expect(
      (await SharedPreferences.getInstance()).getString('themeMode'),
      'dark',
    );
    expect(local.list().single.toJson(), before);
  });

  for (final invalid in <String, Object>{
    'id': '../outside',
    'color': 6,
    'body': 42,
    'mode': 'unknown',
  }.entries) {
    test('便签 ${invalid.key} 无效时拒绝整份备份，不写入前面的有效数据', () async {
      final note = QuickNote.draft().copyWith(body: '原文');
      await local.save(note);
      final file = File(p.join(root.path, 'local', '${note.id}.json'));
      final before = await file.readAsBytes();
      final record = await fixture({
        'schemaVersion': BackupData.currentSchemaVersion,
        'theme': {'mode': 'dark'},
        'notes': [
          note.copyWith(body: '不得覆盖').toJson(),
          {
            ...QuickNote.draft().copyWith(body: '无效').toJson(),
            invalid.key: invalid.value,
          },
        ],
      });
      await expectLater(service.restore(record), throwsFormatException);
      expect(local.list().single.body, '原文');
      expect(await file.readAsBytes(), before);
      expect(await File(p.join(root.path, 'outside.json')).exists(), isFalse);
      expect(
        (await SharedPreferences.getInstance()).getString('themeMode'),
        'light',
      );
    });
  }
}
