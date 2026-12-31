import 'package:markdown/markdown.dart' as md;
import 'package:material_ui/material_ui.dart';

import '../services/app_theme.dart';

/// 只渲染本地文本，不执行 HTML，也不访问链接和远程图片。
class NoteMarkdown extends StatelessWidget {
  const NoteMarkdown({super.key, required this.source});

  final String source;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final document = md.Document(
      extensionSet: md.ExtensionSet.gitHubFlavored,
      encodeHtml: false,
    );
    return DefaultTextStyle.merge(
      style: TextStyle(fontSize: 16, height: 1.65, color: palette.text),
      child: _Preview(palette).blocks(document.parse(source)),
    );
  }
}

class _Preview {
  _Preview(this.palette);

  final AppPalette palette;

  Widget blocks(List<md.Node> nodes) {
    // 紧凑列表中的行内节点没有段落标签，在嵌套块之前合并为同一行。
    final children = <Widget>[];
    var spans = <InlineSpan>[];
    void flush() {
      if (spans.isEmpty) return;
      children.add(Text.rich(TextSpan(children: spans)));
      spans = [];
    }

    for (final node in nodes) {
      final block = node is md.Element ? _block(node) : null;
      if (block == null) {
        spans.add(_inline(node));
      } else {
        flush();
        children.add(block);
      }
    }
    flush();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: children,
    );
  }

  Widget? _block(md.Element node) {
    final children = node.children ?? const [];
    switch (node.tag) {
      case 'p':
        return Text.rich(_inline(node));
      case 'h1' || 'h2' || 'h3' || 'h4' || 'h5' || 'h6':
        return Semantics(
          header: true,
          child: Text.rich(
            _inline(node),
            style: TextStyle(
              height: 1.35,
              fontWeight: FontWeight.w700,
              fontSize: switch (node.tag) {
                'h1' => 24,
                'h2' => 21,
                'h3' => 18,
                _ => 16,
              },
            ),
          ),
        );
      case 'hr':
        return Divider(height: 1, color: palette.outline);
      case 'blockquote':
        return Container(
          decoration: BoxDecoration(
            color: palette.tint,
            border: Border(left: BorderSide(color: palette.link, width: 3)),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: blocks(children),
        );
      case 'pre':
        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: palette.field,
            border: Border.all(color: palette.hairline),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            node.textContent.replaceFirst(RegExp(r'\n$'), ''),
            style: const TextStyle(fontSize: 14),
          ),
        );
      case 'ul' || 'ol':
        final start = int.tryParse(node.attributes['start'] ?? '') ?? 1;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 4,
          children: [
            for (final (i, item) in children.whereType<md.Element>().indexed)
              if (item.attributes['class'] == 'task-list-item')
                blocks(item.children ?? const [])
              else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      node.tag == 'ol' ? '${start + i}.' : '•',
                      style: TextStyle(color: palette.link),
                    ),
                    const SizedBox(width: 8),
                    Expanded(child: blocks(item.children ?? const [])),
                  ],
                ),
          ],
        );
      case 'table':
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Table(
            border: TableBorder.all(color: palette.outline),
            defaultColumnWidth: const IntrinsicColumnWidth(),
            children: [
              for (final group in children.whereType<md.Element>())
                for (final row in group.children!.whereType<md.Element>())
                  TableRow(
                    decoration: group.tag == 'thead'
                        ? BoxDecoration(color: palette.tint)
                        : null,
                    children: [
                      for (final cell in row.children!)
                        Container(
                          constraints: const BoxConstraints(maxWidth: 210),
                          padding: const EdgeInsets.all(8),
                          child: Text.rich(_inline(cell)),
                        ),
                    ],
                  ),
            ],
          ),
        );
      default:
        return null;
    }
  }

  InlineSpan _inline(md.Node node) {
    if (node is! md.Element) return TextSpan(text: node.textContent);
    if (node.tag == 'input') {
      final checked = node.attributes.containsKey('checked');
      return WidgetSpan(
        alignment: PlaceholderAlignment.middle,
        child: Semantics(
          checked: checked,
          child: Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Icon(
              checked ? Icons.check_box : Icons.check_box_outline_blank,
              size: 19,
              color: checked ? palette.success : palette.mutedText,
            ),
          ),
        ),
      );
    }
    if (node.tag == 'br') return const TextSpan(text: '\n');
    if (node.tag == 'img') return TextSpan(text: node.attributes['alt'] ?? '');
    return TextSpan(
      style: switch (node.tag) {
        'strong' || 'th' => const TextStyle(fontWeight: FontWeight.w700),
        'em' => const TextStyle(fontStyle: FontStyle.italic),
        'del' => const TextStyle(decoration: TextDecoration.lineThrough),
        'code' => TextStyle(backgroundColor: palette.tint),
        'a' => TextStyle(
          color: palette.link,
          decoration: TextDecoration.underline,
        ),
        _ => null,
      },
      children: node.children?.map(_inline).toList(),
    );
  }
}
