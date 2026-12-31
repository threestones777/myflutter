import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:intaroado/services/notes_store.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory directory;
  late NotesStore store;

  NotesStore open([Directory? location]) {
    final result = NotesStore(directory: location ?? directory);
    addTearDown(result.dispose);
    return result;
  }

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('intaroado-notes-');
    addTearDown(() => directory.delete(recursive: true));
    store = open();
  });

  test('连续新建不会重名，未输入的草稿不产生文件', () async {
    final drafts = List.generate(100, (_) => QuickNote.draft());
    expect(drafts.map((note) => note.id).toSet(), hasLength(drafts.length));
    await store.save(drafts.first.copyWith(title: '   ', body: '\n'));
    expect(store.loaded, isTrue);
    expect(store.recent, isEmpty);
    expect(directory.listSync(), isEmpty);
  });

  test('已有便签清空后仍能保存，再次读取不会带回旧内容', () async {
    final old = QuickNote.draft().copyWith(body: '旧内容');
    await store.save(old);
    await store.save(old.copyWith(body: ''));
    final reopened = open();
    await reopened.load();
    expect(reopened.find(old.id)?.isEmpty, isTrue);
  });

  test('目录不可用时加载失败，恢复后可重试', () async {
    final path = p.join(directory.path, 'notes');
    final obstruction = await File(path).create();
    final blocked = NotesStore(directory: Directory(path));
    addTearDown(blocked.dispose);
    await expectLater(blocked.load(), throwsA(isA<FileSystemException>()));
    expect(blocked.loaded, isFalse);
    await obstruction.delete();
    await blocked.load();
    expect(blocked.loaded, isTrue);
  });

  test('重复自动保存按调用顺序落盘，重新加载保留正文、格式、标签和时间', () async {
    final note = QuickNote.draft().copyWith(
      title: '周末 🥬',
      body: '草稿',
      mode: NoteMode.checklist,
      color: 5,
      pinned: true,
    );
    await store.save(note);
    final first = store.find(note.id)!;
    const finalText = '- [x] 蔬菜\n- [ ] 牛奶\n';
    await Future.wait([
      store.save(note.copyWith(body: '正在输入')),
      store.save(note.copyWith(body: finalText)),
    ]);
    final saved = store.find(note.id)!;
    expect(saved.createdAt, note.createdAt);
    expect(saved.updatedAt.isAfter(first.updatedAt), isTrue);
    final reloaded = open();
    await reloaded.load();
    final value = reloaded.list().single;
    expect(value.id, note.id);
    expect(value.createdAt, first.createdAt);
    expect(value.updatedAt, saved.updatedAt);
    expect(value.title, note.title);
    expect(value.body, finalText);
    expect(value.pinned, isTrue);
    expect(value.mode, NoteMode.checklist);
    expect(value.color, 5);
    expect(directory.listSync(), hasLength(1));
  });

  test('搜索标题及正文，个人页和列表都优先展示置顶便签', () async {
    final pinned = QuickNote.draft().copyWith(title: 'Trip', pinned: true);
    final first = QuickNote.draft().copyWith(body: '我的 TRIP 计划');
    final second = QuickNote.draft().copyWith(title: 'Second');
    final third = QuickNote.draft().copyWith(title: 'Third');
    final archived = QuickNote.draft().copyWith(title: 'Trip', archived: true);
    final trashed = QuickNote.draft().copyWith(body: 'trip', trashed: true);
    for (final note in [pinned, first, second, third, archived, trashed]) {
      await store.save(note);
    }
    expect(store.list().first.id, pinned.id);
    expect(store.list(query: ' tRiP ').map((e) => e.id), [pinned.id, first.id]);
    expect(store.list(query: '计划').single.id, first.id);
    expect(store.recent.map((e) => e.id), [pinned.id, third.id, second.id]);
    expect(
      store.list(folder: NoteFolder.archived, query: 'trip').single.id,
      archived.id,
    );
    expect(
      store.list(folder: NoteFolder.trash, query: 'trip').single.id,
      trashed.id,
    );
    await store.save(first.copyWith(body: '**修订**', mode: NoteMode.markdown));
    expect(store.recent.map((e) => e.id), [pinned.id, first.id, third.id]);
  });

  test('多条置顶按修改时间排序，重启后保持置顶，取消置顶后回到普通分组', () async {
    final a = QuickNote.draft().copyWith(title: 'A', pinned: true);
    final b = QuickNote.draft().copyWith(title: 'B', pinned: true);
    final c = QuickNote.draft().copyWith(title: 'C');
    for (final note in [a, b, c]) {
      await store.save(note);
    }
    final reopened = open();
    await reopened.load();
    expect(reopened.recent.map((e) => e.title), ['B', 'A', 'C']);
    await reopened.save(b.copyWith(pinned: false));
    expect(reopened.recent.map((e) => e.title), ['A', 'B', 'C']);
  });

  test('归档内容可从回收站恢复，只有回收站中的便签能彻底删除', () async {
    final note = QuickNote.draft().copyWith(title: '保留', archived: true);
    await store.save(note);
    await expectLater(store.purge(note.id), throwsStateError);
    await store.save(note.copyWith(trashed: true));
    final reopened = open();
    await reopened.load();
    expect(reopened.list(folder: NoteFolder.archived), isEmpty);
    final trash = reopened.list(folder: NoteFolder.trash).single;
    await reopened.save(trash.copyWith(trashed: false));
    expect(reopened.list(folder: NoteFolder.archived).single.id, note.id);
    await reopened.save(trash);
    final removal = reopened.purge(note.id);
    final staleWrite = reopened.save(note);
    await expectLater(staleWrite, throwsStateError);
    await removal;
    expect(reopened.find(note.id), isNull);
    await expectLater(store.save(note), throwsA(isA<FileSystemException>()));
    expect(directory.listSync(), isEmpty);
  });

  test('碰到损坏的单条文件和残留临时文件，其他便签仍可读写', () async {
    final bad = File(p.join(directory.path, 'broken.json'));
    await bad.writeAsString('{"id":');
    await File(p.join(directory.path, 'interrupted.tmp')).writeAsString('{}');
    await store.load();
    expect(store.unreadableCount, 1);
    final note = QuickNote.draft().copyWith(body: '新内容');
    await expectLater(
      store.save(note.copyWith(id: 'broken')),
      throwsStateError,
    );
    await store.save(note);
    await expectLater(store.snapshot(), throwsFormatException);
    await expectLater(
      store.restore([note.copyWith(id: 'broken')]),
      throwsStateError,
    );
    expect(await bad.readAsString(), '{"id":');
    final reopened = open();
    await reopened.load();
    expect(reopened.list().single.body, '新内容');
  });

  test('快照等待已排队的保存，包含归档和回收站，保留全部字段', () async {
    final pinned = QuickNote.draft().copyWith(
      body: '- [x] 已办\n- [ ] 待办',
      mode: NoteMode.checklist,
      color: 5,
      pinned: true,
    );
    final archived = QuickNote.draft().copyWith(
      body: '**归档**',
      mode: NoteMode.markdown,
      archived: true,
    );
    final trash = QuickNote.draft().copyWith(title: '已删除', trashed: true);
    await store.save(archived);
    await store.save(trash);
    final pendingSave = store.save(pinned);
    final backup = await store.snapshot();
    await pendingSave;
    expect(
      backup,
      unorderedEquals([
        store.find(pinned.id),
        store.find(archived.id),
        store.find(trash.id),
      ]),
    );

    final destination = Directory(p.join(directory.path, 'new'));
    final restored = open(destination);
    var changes = 0;
    restored.addListener(() => changes++);
    expect(await restored.restore(backup), 3);
    expect(changes, 1);
    final reopened = open(destination);
    await reopened.load();
    for (final note in backup) {
      expect(reopened.find(note.id)?.toJson(), note.toJson());
    }
  });

  test('导入以备份为准，保留其他便签，可恢复彻底删除的便签，重复导入不重复', () async {
    final old = QuickNote.draft().copyWith(title: '备份', pinned: true);
    final purged = QuickNote.draft().copyWith(body: '找回');
    final local = QuickNote.draft().copyWith(body: '本地');
    await store.save(old.copyWith(title: '本地修改', pinned: false));
    await store.save(local);
    await store.save(purged.copyWith(trashed: true));
    await store.purge(purged.id);
    for (var i = 0; i < 2; i++) {
      expect(await store.restore([old, purged]), 2);
      expect(store.activeCount, 3);
      expect(store.recent.first.toJson(), old.toJson());
      expect(store.find(local.id)?.body, '本地');
    }
    await store.save(purged.copyWith(body: '可再次编辑'));
    final reopened = open();
    await reopened.load();
    expect(reopened.find(purged.id)?.body, '可再次编辑');
    expect(reopened.find(old.id)?.toJson(), old.toJson());
  });

  test('整批校验通过才可导入，拒绝非法 ID、颜色、重复 ID', () async {
    final good = QuickNote.draft().copyWith(title: '正常');
    final other = QuickNote.draft();
    for (final bad in [
      other.copyWith(id: '../escape'),
      other.copyWith(id: ''),
      other.copyWith(id: 'x' * 247),
      other.copyWith(color: -1),
      other.copyWith(color: 6),
      good.copyWith(title: '重复'),
    ]) {
      await expectLater(store.restore([good, bad]), throwsFormatException);
    }
    expect(directory.listSync(), isEmpty);
    expect(store.activeCount, 0);
  });

  test('批量导入后续写入失败时不覆盖原件，重试后成功', () async {
    final old = QuickNote.draft().copyWith(title: '原版');
    final next = QuickNote.draft().copyWith(body: '新增');
    final backup = [old.copyWith(title: '备份'), next];
    await store.save(old);
    final blocked = await Directory(
      p.join(directory.path, '${next.id}.json.tmp'),
    ).create();
    await expectLater(
      store.restore(backup),
      throwsA(isA<FileSystemException>()),
    );
    expect(store.find(old.id)?.title, '原版');
    expect(store.find(next.id), isNull);
    expect((await open().snapshot()).single.title, '原版');
    await blocked.delete();
    expect(directory.listSync(), hasLength(1));
    expect(await store.restore(backup), 2);
    expect(store.find(old.id)?.title, '备份');
  });

  test('写入失败时保留上个版本，下次重试仍能成功', () async {
    final original = QuickNote.draft().copyWith(title: '原版');
    await store.save(original);
    final path = directory.path;
    final moved = await directory.rename('$path-temp');
    final obstruction = await File(path).create();
    try {
      await expectLater(
        store.save(original.copyWith(title: '未成功')),
        throwsA(isA<FileSystemException>()),
      );
      expect(store.find(original.id)?.title, '原版');
    } finally {
      await obstruction.delete();
      await moved.rename(path);
    }
    await store.save(original.copyWith(title: '已重试'));
    expect(store.find(original.id)?.title, '已重试');
  });
}
