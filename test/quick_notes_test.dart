import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intaroado/pages/quick_notes.dart';
import 'package:intaroado/services/app_theme.dart';
import 'package:intaroado/services/notes_store.dart';
import 'package:intaroado/widgets/note_markdown.dart';
import 'package:material_ui/material_ui.dart';

import 'localized_app.dart';

Future<NotesStore> _start(
  WidgetTester tester, [
  List<QuickNote> notes = const [],
]) async {
  final dir = Directory.systemTemp.createTempSync('quick-notes-test-');
  addTearDown(() => dir.deleteSync(recursive: true));
  final store = NotesStore(directory: dir);
  await tester.runAsync(() async {
    await store.load();
    for (final note in notes) {
      await store.save(note);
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

Future<void> _until(WidgetTester tester, bool Function() done) async {
  for (var i = 0; i < 100 && !done(); i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 40));
  }
  expect(done(), isTrue);
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder target) async {
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Finder _key(String key) => find.byKey(ValueKey(key));

void main() {
  testWidgets('便签列表和编辑页的状态栏随日夜主题实时切换', (tester) async {
    tester.view.padding = const FakeViewPadding(top: 24);
    addTearDown(tester.view.resetPadding);
    final store = await _start(tester, [
      QuickNote.draft().copyWith(title: '购物清单', color: 3),
    ]);
    Future<void> checkThemes(Finder page) async {
      for (final palette in [AppPalettes.sky, AppPalettes.starry]) {
        await tester.pumpWidget(
          localizedApp(
            ListView(children: [QuickNotesCard(store: store)]),
            theme: buildAppTheme(palette),
          ),
        );
        await tester.pumpAndSettle();
        expect(page, findsOneWidget);
        final style = SystemChrome.latestStyle!;
        expect(style.statusBarColor, Colors.transparent);
        expect(style.statusBarBrightness, palette.brightness);
        expect(
          style.statusBarIconBrightness,
          palette.isDark ? Brightness.light : Brightness.dark,
          reason: palette.nameZh,
        );
      }
    }

    await _tap(tester, find.text('全部'));
    await checkThemes(_key('notes-search'));
    await _tap(tester, find.text('购物清单'));
    await checkThemes(_key('note-title'));
  });

  testWidgets('快速便签总数包含置顶，随新增、归档、删除和恢复更新', (tester) async {
    final store = await _start(tester);
    expect(find.text('0 条'), findsOneWidget);
    final note = QuickNote.draft().copyWith(title: '清单', pinned: true);
    for (final (value, count) in [
      (note, 1),
      (note.copyWith(archived: true), 0),
      (note, 1),
      (note.copyWith(trashed: true), 0),
      (note, 1),
    ]) {
      await tester.runAsync(() => store.save(value));
      await tester.pump();
      expect(find.text('$count 条'), findsOneWidget);
    }
  });

  testWidgets('个人页前三条保留置顶，全部便签可按正文搜索、归档和恢复', (tester) async {
    final store = await _start(tester, [
      for (var i = 0; i < 4; i++)
        QuickNote.draft().copyWith(
          title: '便签$i',
          body: 'Content$i',
          pinned: i == 0,
        ),
    ]);
    expect(find.text('4 条'), findsOneWidget);
    expect(find.text('便签1'), findsNothing);
    expect(find.text('便签2'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('便签0')).dy,
      lessThan(tester.getTopLeft(find.text('便签3')).dy),
    );
    await _tap(tester, find.text('全部'));
    expect(
      tester.getTopLeft(find.text('便签0')).dy,
      lessThan(tester.getTopLeft(find.text('便签3')).dy),
    );
    await tester.enterText(_key('notes-search'), 'cONTent2');
    await tester.pumpAndSettle();
    expect(find.text('便签2'), findsOneWidget);
    expect(find.text('便签3'), findsNothing);
    await _tap(tester, find.byTooltip('更多操作'));
    await _tap(tester, find.text('归档').last);
    await _until(
      tester,
      () => store.list(folder: NoteFolder.archived).isNotEmpty,
    );
    await _tap(tester, find.text('已归档'));
    await _tap(tester, find.byTooltip('更多操作'));
    await _tap(tester, find.text('移入回收站'));
    await _until(tester, () => store.list(folder: NoteFolder.trash).isNotEmpty);
    await _tap(tester, find.text('回收站'));
    await _tap(tester, find.byTooltip('更多操作'));
    await _tap(tester, find.text('恢复'));
    await _until(
      tester,
      () => store.list(folder: NoteFolder.archived).isNotEmpty,
    );
    expect(store.list(folder: NoteFolder.archived).single.title, '便签2');
  });

  testWidgets('实时保存、编辑、置顶、颜色、Markdown 预览及返回前保存', (tester) async {
    final store = await _start(tester);
    await _tap(tester, find.byTooltip('新建便签'));
    await tester.enterText(_key('note-title'), '晨间安排');
    await tester.enterText(_key('note-body'), '## 计划\n- [ ] 今天读书');
    await tester.pump(const Duration(milliseconds: 600));
    await _until(tester, () => store.recent.isNotEmpty);
    final original = store.recent.single;
    await _tap(tester, find.byTooltip('置顶'));
    await _tap(tester, find.byTooltip('颜色标签'));
    await _tap(tester, find.byTooltip('薄荷绿'));
    await _tap(tester, find.text('Markdown'));
    await _tap(tester, find.byTooltip('预览'));
    expect(find.byType(NoteMarkdown), findsOneWidget);
    await _tap(tester, find.byTooltip('编辑源码'));
    await tester.enterText(_key('note-body'), '**新内容**');
    await tester.binding.handlePopRoute();
    await _until(tester, () => store.recent.single.body == '**新内容**');
    expect(store.recent.single.pinned, isTrue);
    expect(store.recent.single.color, 3);
    expect(store.recent.single.createdAt, original.createdAt);
    expect(store.recent.single.mode, NoteMode.markdown);
    await _tap(tester, find.text('晨间安排'));
    expect(find.byType(NoteMarkdown), findsOneWidget);
    expect(
      tester.widget<NoteMarkdown>(find.byType(NoteMarkdown)).source,
      '**新内容**',
    );
  });

  testWidgets('进入后台先保存待办，勾选后再开文稿可切回原文', (tester) async {
    final store = await _start(tester);
    await _tap(tester, find.byTooltip('新建便签'));
    await tester.enterText(_key('note-body'), '- [ ] 看书\n- [x] 买菜');
    await _tap(tester, find.text('待办清单'));
    expect(find.byType(Checkbox), findsNWidgets(2));
    await tester.tap(find.byType(Checkbox).first);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await _until(
      tester,
      () => store.recent.firstOrNull?.body == '- [x] 看书\n- [x] 买菜',
    );
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await _tap(tester, find.text('看书'));
    expect(tester.widget<Checkbox>(find.byType(Checkbox).first).value, isTrue);
    await _tap(tester, find.text('纯文本'));
    expect(
      tester.widget<TextField>(_key('note-body')).controller!.text,
      '- [x] 看书\n- [x] 买菜',
    );
    await tester.binding.handlePopRoute();
    await _until(tester, () => store.recent.first.mode == NoteMode.text);
  });

  testWidgets('回收站可查看内容，永久删除二次确认，取消不丢失', (tester) async {
    final note = QuickNote.draft().copyWith(
      title: '待恢复',
      body: '内容',
      trashed: true,
    );
    final store = await _start(tester, [note]);
    await _tap(tester, find.text('全部'));
    await _tap(tester, find.text('回收站'));
    await _tap(tester, find.text('待恢复'));
    expect(tester.widget<TextField>(_key('note-body')).readOnly, isTrue);
    await _tap(tester, find.byTooltip('更多操作'));
    await _tap(tester, find.text('便签信息'));
    expect(find.text('创建时间'), findsOneWidget);
    expect(find.text('修改时间'), findsOneWidget);
    await _tap(tester, find.text('完成'));
    await _tap(tester, find.byTooltip('更多操作'));
    await _tap(tester, find.text('永久删除'));
    await _tap(tester, find.text('取消'));
    expect(store.find(note.id), isNotNull);
    await _tap(tester, find.byTooltip('更多操作'));
    await _tap(tester, find.text('永久删除'));
    await _tap(tester, find.text('永久删除'));
    await _until(tester, () => store.find(note.id) == null);
    expect(find.text('回收站为空'), findsOneWidget);
  });
}
