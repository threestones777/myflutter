import 'package:flutter_test/flutter_test.dart';
import 'package:intaroado/services/app_theme.dart';
import 'package:intaroado/widgets/note_markdown.dart';
import 'package:material_ui/material_ui.dart';

Widget _preview(String source, {bool dark = false}) => MaterialApp(
  theme: buildAppTheme(dark ? AppPalettes.night.first : AppPalettes.day.first),
  home: Scaffold(
    body: SingleChildScrollView(
      child: SizedBox(width: 240, child: NoteMarkdown(source: source)),
    ),
  ),
);

void main() {
  testWidgets('离线预览标题、混排、引用和代码，图片仅显示说明', (tester) async {
    const source = '''
# 购物计划

**牛奶** 和 *面包*，参考 [清单](https://example.org)。

> 今日采购

![说明文字](https://example.org/cover.png)

```dart
if (a < b && b > 0) {}
```
''';
    await tester.pumpWidget(_preview(source));
    expect(find.text('购物计划'), findsOneWidget);
    expect(find.text('牛奶 和 面包，参考 清单。'), findsOneWidget);
    expect(find.text('今日采购'), findsOneWidget);
    expect(find.text('说明文字'), findsOneWidget);
    expect(find.byType(Image), findsNothing);
    expect(find.text('if (a < b && b > 0) {}'), findsOneWidget);
    expect(
      tester.widget<NoteMarkdown>(find.byType(NoteMarkdown)).source,
      source,
    );
  });

  testWidgets('深色窄屏下显示待办状态、有序列表、宽表格和长文字', (tester) async {
    await tester.pumpWidget(
      _preview('''
- [ ] 未完成
- [x] 已完成

3. 第三项
4. 第四项

| 名称 | 日期 | 进度 |
| --- | --- | --- |
| 计划 | 周五 | 20% |

${'这是一段较长的便签。' * 160}
''', dark: true),
    );
    expect(find.byIcon(Icons.check_box_outline_blank), findsOneWidget);
    expect(find.byIcon(Icons.check_box), findsOneWidget);
    expect(find.text('3.'), findsOneWidget);
    expect(find.text('4.'), findsOneWidget);
    expect(find.text('周五'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(_preview('## 已更新'));
    expect(find.text('已更新'), findsOneWidget);
    expect(find.text('周五'), findsNothing);
  });
}
