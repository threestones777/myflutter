import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intaroado/services/backup_service.dart';
import 'package:intaroado/services/note_cipher.dart';
import 'package:intaroado/services/notes_store.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import 'backup_test.dart' show MemoryBackupStorage, mockBackupChannels;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const password = ' 便签密码🍀1234 ';
  const other = '另一个密码 5678';
  const backupPassword = '备份用密码 9012';
  final wrongPassword = throwsA(isA<NoteAuthenticationException>());
  late Directory root;
  late NotesStore store;
  late MemoryBackupStorage storage;
  late BackupService backup;
  late QuickNote note;

  NotesStore open([String name = 'local']) {
    final notes = NotesStore(directory: Directory(p.join(root.path, name)));
    addTearDown(notes.dispose);
    return notes;
  }

  Future<NoteSession> keep(Future<NoteSession> result) async {
    final session = await result;
    addTearDown(session.dispose);
    return session;
  }

  File file() => File(p.join(root.path, 'local', '${note.id}.json'));

  void checkHidden(String raw) {
    for (final text in ['保密内容', '编辑后的私密正文', password, other]) {
      expect(raw, isNot(contains(text)));
    }
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    mockBackupChannels();
    root = await Directory.systemTemp.createTemp('locked-notes-');
    addTearDown(() => root.delete(recursive: true));
    store = open();
    storage = MemoryBackupStorage();
    backup = BackupService(storage: storage, notesStore: store);
    note = QuickNote.draft().copyWith(
      title: '私密计划',
      body: '- [x] 保密内容',
      mode: NoteMode.checklist,
      pinned: true,
      color: 4,
    );
  });

  tearDown(() {
    for (final channel in ['call_blocker', 'network_control', 'contacts']) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(MethodChannel('intaroado/$channel'), null);
    }
  });

  test('加密便签可显示和搜索标题，解锁后列表、搜索及快照仍不泄露正文', () async {
    final plain = QuickNote.draft().copyWith(title: '公开购物单', body: '水果');
    await store.save(plain);
    await store.save(note);
    final session = await keep(store.setPassword(note, password));
    expect(session.read().body, note.body);
    expect(session.read().mode, NoteMode.checklist);
    expect(store.activeCount, 2);
    final locked = store.recent.first;
    expect(locked.id, note.id);
    expect(locked.isLocked, isTrue);
    expect(locked.isEmpty, isFalse);
    expect(locked.title, note.title);
    expect(locked.body, isEmpty);
    expect(locked.color, note.color);
    expect(store.find(note.id), same(locked));
    expect(store.list(query: '私密').single, same(locked));
    expect(store.list(query: '保密内容'), isEmpty);
    expect(store.list(query: '水果').single.id, plain.id);
    expect(store.find(plain.id)!.isLocked, isFalse);
    expect(store.find(plain.id)!.title, plain.title);
    expect(
      locked.toJson().keys,
      isNot(anyElement(isIn(['mode', 'title', 'body']))),
    );
    expect(locked.toJson()['displayTitle'], note.title);
    checkHidden(await file().readAsString());
    checkHidden(jsonEncode(await store.snapshot()));
    await expectLater(store.save(note), throwsStateError);
    await expectLater(store.setPassword(note, other), throwsStateError);
    await expectLater(store.unlock(note.id, password.trim()), wrongPassword);
    expect(store.find(note.id), same(locked));
    await store.save(plain.copyWith(body: '修改后的水果清单'));
    expect(store.list(query: '修改后的水果').single.id, plain.id);
  });

  test('旧加密便签仅在成功解锁后补齐标题，保留时间和密文，重新打开可直接显示', () async {
    await keep(store.setPassword(note, password));
    final legacy = store.find(note.id)!.toJson()..remove('displayTitle');
    await file().writeAsString(jsonEncode(legacy));
    final reloaded = open();
    await reloaded.load();
    expect(reloaded.find(note.id)!.title, isEmpty);
    expect(reloaded.list(query: note.title), isEmpty);
    await expectLater(reloaded.unlock(note.id, other), wrongPassword);
    expect(jsonDecode(await file().readAsString()), legacy);

    final session = await keep(reloaded.unlock(note.id, password));
    expect(session.read().body, note.body);
    expect(reloaded.recent.single.title, note.title);
    expect(jsonDecode(await file().readAsString()), {
      ...legacy,
      'displayTitle': note.title,
    });
    final restarted = open();
    await restarted.load();
    expect(restarted.list(query: note.title).single.isLocked, isTrue);
    expect(restarted.find(note.id)!.body, isEmpty);
    await reloaded.save(
      session.read().copyWith(title: '新标题'),
      session: session,
    );
    expect(reloaded.recent.single.title, '新标题');
    expect(reloaded.list(query: note.title), isEmpty);
    checkHidden(await file().readAsString());
  });

  test('多条密码彼此独立，同一会话连续自动保存，重启后只能用对应密码打开', () async {
    final second = QuickNote.draft().copyWith(body: '第二条正文');
    final session = await keep(store.setPassword(note, password));
    final secondSession = await keep(store.setPassword(second, other));
    await expectLater(store.unlock(second.id, password), wrongPassword);
    await expectLater(
      store.save(note, session: secondSession),
      throwsStateError,
    );
    final before = store.find(note.id)!;
    final edited = session.read().copyWith(mode: NoteMode.markdown);
    final firstSave = store.save(
      edited.copyWith(body: '过渡内容'),
      session: session,
    );
    final lastSave = store.save(
      edited.copyWith(title: '修改后的标题', body: '编辑后的私密正文'),
      session: session,
    );
    final snapshot = await store.snapshot();
    await Future.wait([firstSave, lastSave]);
    checkHidden(jsonEncode(snapshot));
    checkHidden(await file().readAsString());
    expect(session.read().body, '编辑后的私密正文');
    expect(session.read().createdAt, before.createdAt);
    expect(session.read().updatedAt.isAfter(before.updatedAt), isTrue);
    session.dispose();
    await expectLater(store.save(edited, session: session), throwsStateError);
    final reopened = open();
    await reopened.load();
    expect(reopened.activeCount, 2);
    expect(reopened.list().every((n) => n.isLocked), isTrue);
    expect(reopened.find(note.id)!.title, '修改后的标题');
    expect(reopened.find(second.id)!.title, isEmpty);
    expect(reopened.list(query: '第二条正文'), isEmpty);
    final first = await keep(reopened.unlock(note.id, password));
    expect(first.read().mode, NoteMode.markdown);
    expect(first.read().body, '编辑后的私密正文');
    final next = await keep(reopened.unlock(second.id, other));
    expect(next.read().body, second.body);
  });

  test('修改和移除密码需要当前密码，旧会话的延迟保存不能覆盖新版', () async {
    final old = await keep(store.setPassword(note, password));
    final previous = await file().readAsString();
    await expectLater(
      store.changePassword(note.id, other, password),
      wrongPassword,
    );
    await expectLater(store.removePassword(note.id, other), wrongPassword);
    expect(await file().readAsString(), previous);

    final changed = await keep(store.changePassword(note.id, password, other));
    await expectLater(store.unlock(note.id, password), wrongPassword);
    await expectLater(
      store.save(note.copyWith(body: '错误覆盖'), session: old),
      throwsStateError,
    );
    checkHidden(await file().readAsString());
    expect(changed.read().title, note.title);
    await store.removePassword(note.id, other);
    await expectLater(store.save(note, session: changed), throwsStateError);
    final reopened = open();
    await reopened.load();
    final visible = reopened.list(query: '保密内容').single;
    expect(visible.isLocked, isFalse);
    expect(visible.title, note.title);
    expect(visible.mode, NoteMode.checklist);
    expect(visible.toJson(), isNot(contains('encryptedContent')));
    await reopened.save(visible.copyWith(body: '普通编辑'));
    expect(reopened.find(note.id)!.body, '普通编辑');
  });

  test('普通和加密备份均保留单条密码、回收站状态和归档归属', () async {
    final session = await keep(store.setPassword(note, password));
    await store.save(
      session.read().copyWith(archived: true, trashed: true),
      session: session,
    );
    final record = store.find(note.id)!;
    await backup.security.setEnabled(false);
    final plain = await backup.exportBackup();
    final raw = utf8.decode(await storage.read(plain));
    checkHidden(raw);
    expect(BackupData.decode(raw)!.notes.single.toJson(), record.toJson());
    await backup.security.setEnabled(true);
    final encrypted = await backup.exportBackup(password: backupPassword);
    for (final source in [plain, encrypted]) {
      final target = open(source.name);
      final restore = BackupService(storage: storage, notesStore: target);
      final result = await restore.restore(source, password: backupPassword);
      expect(result.restoredNotes, 1);
      expect(result.hasWarnings, isFalse);
      expect(
        target.list(folder: NoteFolder.trash).single.toJson(),
        record.toJson(),
      );
      await expectLater(target.purge(note.id), throwsStateError);
      await expectLater(target.unlock(note.id, backupPassword), wrongPassword);
      final unlocked = await keep(target.unlock(note.id, password));
      expect(unlocked.read().body, note.body);
      await target.save(
        unlocked.read().copyWith(trashed: false),
        session: unlocked,
      );
      expect(target.list(folder: NoteFolder.archived).single.isLocked, isTrue);
      expect(
        target.list(folder: NoteFolder.archived, query: note.title).single.id,
        note.id,
      );
      expect(target.list(folder: NoteFolder.archived, query: '保密内容'), isEmpty);
    }
  });

  test('旧明文备份跳过同 ID 加密便签，仍恢复其余普通便签并返回警告', () async {
    await keep(store.setPassword(note, password));
    final before = await file().readAsString();
    final plain = QuickNote.draft().copyWith(title: '可恢复的便签');
    final old = await storage.write(
      'backup-20261224-163000.json',
      utf8.encode(
        jsonEncode({
          'schemaVersion': 1,
          'notes': [note, plain],
        }),
      ),
    );
    final result = await backup.restore(old);
    expect(result.warnings, contains('lockedNotes'));
    expect(result.restoredNotes, 1);
    expect(await file().readAsString(), before);
    expect(store.find(note.id)!.isLocked, isTrue);
    expect(store.find(plain.id)!.title, plain.title);
  });

  test('密文结构损坏或混入明文时拒绝整批还原，损坏的本地文件原样保留', () async {
    await keep(store.setPassword(note, password));
    final valid = store.find(note.id)!.toJson();
    final plain = QuickNote.draft().copyWith(body: '不可部分写入');
    for (final invalid in [
      {...valid, 'encryptedContent': 'invalid!'},
      {...valid, 'encryptedContent': null},
      {...valid, 'displayTitle': 11},
      for (final key in ['title', 'body', 'mode']) {...valid, key: 'text'},
    ]) {
      final raw = jsonEncode({
        'schemaVersion': 1,
        'notes': [plain, invalid],
      });
      final record = await storage.write(
        'backup-20261224-163000.json',
        utf8.encode(raw),
      );
      await expectLater(backup.restore(record), throwsFormatException);
      expect(store.find(plain.id), isNull);
      expect(store.find(note.id)!.toJson(), valid);
    }
    final malformed = jsonEncode({...valid, 'encryptedContent': 'incomplete'});
    await file().writeAsString(malformed);
    final reopened = open();
    await reopened.load();
    expect(reopened.unreadableCount, 1);
    expect(reopened.find(note.id), isNull);
    await expectLater(reopened.snapshot(), throwsFormatException);
    expect(await file().readAsString(), malformed);
  });
}
