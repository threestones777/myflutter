import 'dart:math' as math;

import 'package:intaroado/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../services/reading_document.dart';
import 'reader_settings.dart';

/// 滚动阅读和分页阅读共用媒体预览。预览占用固定高度，图片加载不改变页码。
class ReadingBlockView extends StatelessWidget {
  const ReadingBlockView({
    super.key,
    required this.block,
    required this.settings,
    this.fontFamily,
  });

  final ReadingBlock block;
  final ReaderSettings settings;
  final String? fontFamily;

  static const _rowHeight = 40.0;
  static const _tableHeaderHeight = 32.0;

  static double previewHeight(ReadingBlock block, double width) {
    final rows = block.table;
    if (rows != null) {
      return _tableHeaderHeight + _rowHeight * math.min(rows.length, 5);
    }
    return math.min(width * 0.9, 360.0);
  }

  @override
  Widget build(BuildContext context) {
    if (block.image == null && block.table == null) {
      final style = TextStyle(
        color: settings.theme.text,
        fontFamily: fontFamily,
        fontSize: settings.fontSize,
        height: settings.lineHeight,
        fontWeight: block.bold ? FontWeight.bold : null,
        fontStyle: block.italic ? FontStyle.italic : null,
      );
      if (!settings.firstLineIndent) {
        return Text(block.text, style: style, textAlign: TextAlign.justify);
      }
      return Text.rich(
        TextSpan(
          children: [
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: SizedBox(width: settings.fontSize * 2),
            ),
            TextSpan(text: block.text),
          ],
        ),
        style: style,
        textAlign: TextAlign.justify,
      );
    }

    final l10n = AppLocalizations.of(context);
    final rows = block.table;
    final label = rows == null ? l10n.novelExpandImage : l10n.novelExpandTable;
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _expand(context),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final height = constraints.constrainHeight(
              previewHeight(block, constraints.maxWidth),
            );
            return SizedBox(
              height: height,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: rows == null
                    ? Stack(
                        fit: StackFit.expand,
                        children: [
                          _image(expanded: false),
                          Positioned(
                            right: 6,
                            bottom: 6,
                            child: DecoratedBox(
                              decoration: const BoxDecoration(
                                color: Colors.black54,
                                shape: BoxShape.circle,
                              ),
                              child: const Padding(
                                padding: EdgeInsets.all(6),
                                child: Icon(
                                  Icons.zoom_in,
                                  size: 18,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ],
                      )
                    : _tablePreview(rows, height, constraints.maxWidth),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _image({required bool expanded}) {
    final limit = expanded ? 4096 : 1280;
    return Image(
      image: ResizeImage(
        MemoryImage(block.image!),
        policy: ResizeImagePolicy.fit,
        width: limit,
        height: limit,
      ),
      fit: BoxFit.contain,
      errorBuilder: (_, _, _) =>
          Icon(Icons.broken_image_outlined, color: settings.theme.text),
    );
  }

  void _expand(BuildContext context) {
    final rows = block.table;
    showDialog<void>(
      context: context,
      useSafeArea: false,
      builder: (context) => ReaderScaffold(
        theme: settings.theme,
        body: SafeArea(
          child: Column(
            children: [
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: CloseButton(color: settings.theme.text),
              ),
              Expanded(
                child: rows == null
                    ? InteractiveViewer(
                        maxScale: 8,
                        child: SizedBox.expand(child: _image(expanded: true)),
                      )
                    : _fullTable(rows),
              ),
            ],
          ),
        ),
      ),
    );
  }

  int _columns(List<List<String>> rows) =>
      rows.fold(1, (count, row) => math.max(count, row.length));

  Widget _tablePreview(List<List<String>> rows, double height, double width) {
    final theme = settings.theme;
    final columns = _columns(rows);
    final shown = columns.clamp(1, (width / 88).floor().clamp(1, 4));
    final count = ((height - _tableHeaderHeight) / _rowHeight).floor().clamp(
      0,
      rows.length,
    );
    return ColoredBox(
      color: theme.surface,
      child: Column(
        children: [
          SizedBox(
            height: math.min(_tableHeaderHeight, height),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${rows.length} × $columns',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, color: theme.accent),
                    ),
                  ),
                  Icon(Icons.open_in_full, size: 16, color: theme.accent),
                ],
              ),
            ),
          ),
          for (var index = 0; index < count; index++)
            SizedBox(
              height: _rowHeight,
              child: _row(rows[index], index, shown, preview: true),
            ),
        ],
      ),
    );
  }

  Widget _fullTable(List<List<String>> rows) {
    final columns = _columns(rows);
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: math.max(
            constraints.maxWidth,
            columns * settings.fontSize * 9,
          ),
          child: ListView.builder(
            itemCount: rows.length,
            itemBuilder: (_, index) =>
                _row(rows[index], index, columns, preview: false),
          ),
        ),
      ),
    );
  }

  Widget _row(
    List<String> row,
    int index,
    int columns, {
    required bool preview,
  }) {
    final theme = settings.theme;
    final style = TextStyle(
      fontSize: preview ? 14 : settings.fontSize,
      fontFamily: fontFamily,
      fontWeight: index == 0 ? FontWeight.w600 : null,
      color: theme.text,
      height: 1.3,
    );
    final line = BorderSide(color: theme.text.withValues(alpha: 0.14));
    return Table(
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      border: TableBorder(verticalInside: line, bottom: line),
      children: [
        TableRow(
          decoration: BoxDecoration(
            color: index.isEven ? theme.surface : theme.background,
          ),
          children: [
            for (var i = 0; i < columns; i++)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                child: Text(
                  i < row.length ? row[i] : '',
                  maxLines: preview ? 1 : null,
                  overflow: preview ? TextOverflow.ellipsis : TextOverflow.clip,
                  style: style,
                ),
              ),
          ],
        ),
      ],
    );
  }
}
