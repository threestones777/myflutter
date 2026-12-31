import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intaroado/pages/quick_notes.dart';
import 'package:intaroado/services/notes_store.dart';
import 'package:material_ui/material_ui.dart';

import 'localized_app.dart';

const _password = ' 独立便签🔐123 ';
const _replacement = '另一条密码9876';
const _error = '密码错误或便签已损坏';

Finder _key(String key) => find.byKey(ValueKey(key));

Future<NotesStore> _start(
  WidgetTester tester, {
  bool locked = true,
  List<QuickNote> extraLocked = const [],
}) async {
  final dir = Directory.systemTemp.createTempSync('locked-notes-ui-');
  addTearDown(() => dir.deleteSync(recursive: true));
  final store = NotesStore(directory: dir);
  addTearDown(store.dispose);
  await tester.runAsync(() async {
    await store.save(QuickNote.draft().copyWith(title: '普通便签', body: '买水果'));
    final note = QuickNote.draft().copyWith(
      id: 'private',
      title: '日记标题',
      body: '日记内容',
      pinned: true,
    );
    await store.save(note);
    if (locked) (await store.setPassword(note, _password)).dispose();
    for (final extra in extraLocked) {
      (await store.setPassword(extra, _replacement)).dispose();
    }
  });
  await tester.binding.setSurfaceSize(const Size(360, 750));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    localizedApp(ListView(children: [QuickNotesCard(store: store)])),
  );
  await tester.pumpAndSettle();
  return store;
}

// 文件读写及密钥派生运行在真实事件循环中，不能只推进测试时钟。
Future<void> _until(WidgetTester tester, bool Function() ready) async {
  for (var i = 0; i < 500 && !ready(); i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 40));
  }
  expect(ready(), isTrue);
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump();
}

Future<void> _tap(WidgetTester tester, Finder target) async {
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> _action(WidgetTester tester, String label) async {
  await _tap(tester, find.byTooltip('更多操作'));
  await _tap(tester, find.text(label));
}

Future<void> _submit(
  WidgetTester tester, {
  String? current,
  String? next,
  String? confirmation,
  String? error,
}) async {
  if (current != null) {
    await tester.enterText(_key('note-password-current'), current);
  }
  if (next != null) {
    await tester.enterText(_key('note-password-new'), next);
    await tester.enterText(_key('note-password-confirm'), confirmation ?? next);
  }
  await tester.pump();
  final button = _key('note-password-submit');
  await tester.tap(button);
  await _until(
    tester,
    () => error == null
        ? button.evaluate().isEmpty
        : find.text(error).evaluate().isNotEmpty,
  );
}

void _expectLockedTitle(WidgetTester tester, String title) {
  final label = find.text(title);
  expect(label, findsOneWidget);
  final lock = find.descendant(
    of: find.ancestor(of: label, matching: find.byType(InkWell)),
    matching: find.byIcon(Icons.lock_outline_rounded),
  );
  expect(lock, findsOneWidget);
  expect(tester.getTopRight(lock).dx, lessThan(tester.getTopLeft(label).dx));
}

Future<void> _lock(WidgetTester tester, {String title = '日记标题'}) async {
  await tester.tap(find.byTooltip('立即锁定'));
  await _until(tester, () => _key('note-title').evaluate().isEmpty);
  _expectLockedTitle(tester, title);
}

String _body(WidgetTester tester) =>
    tester.widget<TextField>(_key('note-body')).controller!.text;

void main() {
  testWidgets('加密便签显示带锁标题，可按标题搜索但不匹配正文，普通便签仍能直接打开', (tester) async {
    final store = await _start(tester, locked: false);
    await _tap(tester, find.text('日记标题'));
    await _action(tester, '设置密码');
    expect(
      tester.widget<TextField>(_key('note-password-new')).obscureText,
      isTrue,
    );
    await _submit(
      tester,
      next: _password,
      confirmation: _password.trim(),
      error: '两次输入的密码不一致',
    );
    expect(store.find('private')!.isLocked, isFalse);
    await _submit(tester, next: _password);
    expect(_body(tester), '日记内容');
    expect(store.find('private')!.isLocked, isTrue);
    await _lock(tester);
    expect(find.byIcon(Icons.lock_outline_rounded), findsOneWidget);
    expect(find.text('日记内容'), findsNothing);
    expect(find.text('2 条'), findsOneWidget);
    await _tap(tester, find.text('全部'));
    _expectLockedTitle(tester, '日记标题');
    expect(find.text('日记内容'), findsNothing);
    await tester.enterText(_key('notes-search'), '日记');
    await tester.pump();
    _expectLockedTitle(tester, '日记标题');
    expect(find.text('普通便签'), findsNothing);
    await tester.enterText(_key('notes-search'), '内容');
    await tester.pump();
    expect(find.text('此处没有匹配的便签'), findsOneWidget);
    await tester.enterText(_key('notes-search'), '水果');
    await tester.pump();
    await _tap(tester, find.text('普通便签'));
    expect(_body(tester), '买水果');
    expect(find.byTooltip('立即锁定'), findsNothing);
  });

  testWidgets('多条加密便签按标题区分，无标题时不使用正文首行', (tester) async {
    await _start(
      tester,
      extraLocked: [
        QuickNote.draft().copyWith(title: '出行计划', body: '目的地'),
        QuickNote.draft().copyWith(title: '   ', body: '隐藏首行\n隐藏次行'),
      ],
    );
    for (final full in [false, true]) {
      if (full) await _tap(tester, find.text('全部'));
      for (final title in ['日记标题', '出行计划', '已加密便签']) {
        _expectLockedTitle(tester, title);
      }
      expect(find.byIcon(Icons.lock_outline_rounded), findsNWidgets(3));
      expect(find.textContaining('隐藏'), findsNothing);
      expect(find.text('目的地'), findsNothing);
      expect(find.text('日记内容'), findsNothing);
    }
    await _tap(tester, find.text('出行计划'));
    expect(find.text('解锁便签'), findsOneWidget);
    expect(_key('note-body'), findsNothing);
    await _submit(tester, current: _replacement);
    expect(_body(tester), '目的地');
  });

  testWidgets('错误密码重试，自动保存保持加密，切后台立即遮挡并再次验证', (tester) async {
    final store = await _start(tester);
    await _tap(tester, find.text('日记标题'));
    expect(find.text('解锁便签'), findsOneWidget);
    expect(_key('note-body'), findsNothing);
    await _submit(tester, current: _password.trim(), error: _error);
    expect(_key('note-body'), findsNothing);
    expect(
      tester.widget<TextField>(_key('note-password-current')).controller!.text,
      isEmpty,
    );
    await _submit(tester, current: _password);
    expect(_body(tester), '日记内容');
    final before = store.find('private');
    await tester.enterText(_key('note-body'), '编辑后的日记');
    await tester.pump(const Duration(milliseconds: 450));
    await _until(tester, () => store.find('private') != before);
    expect(store.find('private')!.isLocked, isTrue);
    expect(store.list(query: '编辑后'), isEmpty);
    await tester.enterText(_key('note-body'), '退出前最后一笔');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    expect(_key('note-body'), findsNothing);
    expect(find.text('日记标题'), findsNothing);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await _until(
      tester,
      () => tester.widget<FilledButton>(_key('note-unlock')).onPressed != null,
    );
    await _tap(tester, _key('note-unlock'));
    await _submit(tester, current: _password);
    expect(_body(tester), '退出前最后一笔');
    await tester.binding.handlePopRoute();
    await _until(tester, () => _key('note-body').evaluate().isEmpty);
    await _tap(tester, find.text('日记标题'));
    expect(find.text('解锁便签'), findsOneWidget);
    expect(_key('note-body'), findsNothing);
    await _tap(tester, find.text('取消'));
    _expectLockedTitle(tester, '日记标题');
  });

  testWidgets('在解锁对话框期间切后台，取消后仍可安全返回列表', (tester) async {
    await _start(tester);
    await _tap(tester, find.text('日记标题'));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    if (find.text('取消').evaluate().isNotEmpty) {
      await _tap(tester, find.text('取消'));
    }
    expect(_key('note-body'), findsNothing);
    if (_key('note-unlock').evaluate().isNotEmpty) {
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    }
    expect(find.text('普通便签'), findsOneWidget);
    _expectLockedTitle(tester, '日记标题');
  });

  testWidgets('修改和移除密码都验证原密码，移除后可直接编辑原文', (tester) async {
    final store = await _start(tester);
    await _tap(tester, find.text('日记标题'));
    await _submit(tester, current: _password);
    await _action(tester, '修改密码');
    await _submit(
      tester,
      current: 'incorrect',
      next: _replacement,
      error: _error,
    );
    await _submit(tester, current: _password, next: _replacement);
    await _lock(tester);
    await _tap(tester, find.text('日记标题'));
    await _submit(tester, current: _password, error: _error);
    await _submit(tester, current: _replacement);
    expect(_body(tester), '日记内容');
    await _action(tester, '移除密码');
    await _submit(tester, current: _password, error: _error);
    expect(store.find('private')!.isLocked, isTrue);
    await _submit(tester, current: _replacement);
    expect(store.find('private')!.isLocked, isFalse);
    expect(find.byTooltip('立即锁定'), findsNothing);
    await tester.binding.handlePopRoute();
    await _until(tester, () => _key('note-body').evaluate().isEmpty);
    await _tap(tester, find.text('日记标题'));
    expect(_body(tester), '日记内容');
    expect(tester.widget<TextField>(_key('note-body')).readOnly, isFalse);
  });

  testWidgets('空白便签可先设密码再输入，未打开受保护内容时恢复最近任务预览', (tester) async {
    final store = await _start(tester, locked: false);
    const channel = MethodChannel('intaroado/note_privacy');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final visibility = <bool>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      visibility.add(call.arguments as bool);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await _tap(tester, find.byTooltip('新建便签'));
    await _action(tester, '设置密码');
    await _submit(tester, next: '123', error: '密码至少需要 8 个字符');
    expect(store.activeCount, 2);
    await _submit(tester, next: _password);
    expect(visibility, [true]);
    await tester.enterText(_key('note-title'), '第一行就加密');
    await tester.enterText(_key('note-body'), '- [x] 已完成');
    await _tap(tester, find.text('待办清单'));
    await _lock(tester, title: '第一行就加密');
    await tester.pumpAndSettle();
    expect(visibility, [true, false]);
    expect(store.activeCount, 3);
    expect(find.textContaining('已完成'), findsNothing);
    expect(find.text('1/1'), findsNothing);
    await _tap(tester, find.text('第一行就加密'));
    await _submit(tester, current: _password);
    expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, true);
    expect(find.text('第一行就加密'), findsOneWidget);
    await _lock(tester, title: '第一行就加密');
  });

  testWidgets('在全部列表中可直接设置密码，归档和回收站保持上锁', (tester) async {
    final store = await _start(tester, locked: false);
    await _tap(tester, find.text('全部'));
    await _tap(tester, find.byTooltip('更多操作').first);
    await _tap(tester, find.text('设置密码'));
    await _submit(tester, next: _password);
    expect(store.find('private')!.isLocked, true);
    for (final (action, folder) in [('归档', '已归档'), ('移入回收站', '回收站')]) {
      _expectLockedTitle(tester, '日记标题');
      expect(find.text('日记内容'), findsNothing);
      await _tap(tester, find.text('日记标题'));
      await _submit(tester, current: _password);
      await _tap(tester, find.byTooltip('更多操作'));
      await tester.tap(find.text(action).last);
      await _until(tester, () => _key('note-body').evaluate().isEmpty);
      await _tap(tester, find.text(folder));
    }
    expect(store.find('private')!.isLocked, true);
    expect(store.find('private')!.trashed, true);
    _expectLockedTitle(tester, '日记标题');
    expect(find.text('日记内容'), findsNothing);
    await _tap(tester, find.text('日记标题'));
    expect(_key('note-body'), findsNothing);
    await _submit(tester, current: _password);
    expect(tester.widget<TextField>(_key('note-body')).readOnly, true);
    expect(_body(tester), '日记内容');
  });
}
