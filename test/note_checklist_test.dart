import 'package:flutter_test/flutter_test.dart';
import 'package:intaroado/services/app_theme.dart';
import 'package:intaroado/widgets/note_checklist.dart';
import 'package:material_ui/material_ui.dart';

Widget _editor(String source, ValueChanged<String> onChanged) {
  return MaterialApp(
    theme: buildAppTheme(AppPalettes.night.first),
    home: Scaffold(
      body: SingleChildScrollView(
        child: NoteChecklist(
          initialBody: source,
          onChanged: onChanged,
          addLabel: '添加待办',
          itemHint: '待办事项',
          removeLabel: '移除此项',
        ),
      ),
    ),
  );
}

void main() {
  test('普通行变成待办，已有任务的状态与缩进保留，重复转换不重复标记', () {
    const input = '买菜\r\n- [x] 洗衣\r\n  - [X] 晾干\n- [ ] 做饭';
    const expected = '- [ ] 买菜\n- [x] 洗衣\n  - [X] 晾干\n- [ ] 做饭';
    expect(asChecklist(input), expected);
    expect(asChecklist(expected), expected);
    expect(asChecklist(' \n\t'), isEmpty);
  });

  testWidgets('勾选、取消和修改立即同步 Markdown 原文，父页重建不丢焦点', (tester) async {
    var body = '- [ ] A\n- [X] B';
    void update(String text) => body = text;

    await tester.pumpWidget(_editor(body, update));
    final boxes = find.byType(Checkbox);
    final fields = find.byType(TextField);
    expect(tester.widget<Checkbox>(boxes.last).value, isTrue);
    await tester.tap(boxes.first);
    await tester.pumpAndSettle();
    expect(body, '- [x] A\n- [X] B');
    expect(
      tester.widget<TextField>(fields.first).style?.decoration,
      TextDecoration.lineThrough,
    );
    await tester.tap(boxes.last);
    await tester.enterText(fields.last, '写信');
    expect(body, '- [x] A\n- [ ] 写信');
    await tester.pumpWidget(_editor(body, update));
    expect(tester.widget<TextField>(fields.last).focusNode!.hasFocus, isTrue);
  });

  testWidgets('回车在当前行下方插入可输入的新项，删除项后仍可继续输入', (tester) async {
    var body = '- [ ] 甲\n- [x] 丙';
    await tester.pumpWidget(_editor(body, (text) => body = text));
    final fields = find.byType(TextField);
    await tester.showKeyboard(fields.first);
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pumpAndSettle();
    expect(fields, findsNWidgets(3));
    expect(tester.widget<TextField>(fields.at(1)).focusNode!.hasFocus, isTrue);
    await tester.enterText(fields.at(1), '乙');
    expect(body, '- [ ] 甲\n- [ ] 乙\n- [x] 丙');
    await tester.tap(find.byTooltip('移除此项').at(1));
    await tester.pumpAndSettle();
    expect(body, '- [ ] 甲\n- [x] 丙');
    await tester.tap(find.text('添加待办'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(fields.last).focusNode!.hasFocus, isTrue);
    await tester.enterText(fields.last, '丁');
    expect(body, '- [ ] 甲\n- [x] 丙\n- [ ] 丁');
  });

  testWidgets('窄屏粘贴多行，保留复选状态，删空无残余标记', (tester) async {
    await tester.binding.setSurfaceSize(const Size(285, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final changes = <String>[];
    await tester.pumpWidget(_editor('', changes.add));
    final fields = find.byType(TextField);
    expect(changes, isEmpty);
    final longLine = '根据实际长度自动换行' * 3;
    await tester.enterText(fields.first, '- [x] A\n$longLine\n- [ ] C');
    await tester.pumpAndSettle();
    expect(fields, findsNWidgets(3));
    expect(tester.widget<Checkbox>(find.byType(Checkbox).first).value, isTrue);
    expect(changes.last, '- [x] A\n- [ ] $longLine\n- [ ] C');
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byTooltip('移除此项').first);
      await tester.pumpAndSettle();
    }
    expect(changes.last, isEmpty);
    expect(fields, findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
