import 'package:material_ui/material_ui.dart';

import '../services/app_theme.dart';

final _lineBreak = RegExp(r'\r\n?|\n');
final _marker = RegExp(r'^([ \t]*)- \[([ xX])\](?:[ \t]|$)');

/// 普通行加上待办标记。保留已有任务的勾选状态与缩进。
String asChecklist(String source) => source
    .split(_lineBreak)
    .where((line) => line.trim().isNotEmpty)
    .map((line) => _marker.hasMatch(line) ? line : '- [ ] $line')
    .join('\n');

class NoteChecklist extends StatefulWidget {
  const NoteChecklist({
    super.key,
    required this.initialBody,
    required this.onChanged,
    required this.addLabel,
    required this.itemHint,
    required this.removeLabel,
    this.autofocus = false,
    this.private = false,
  });

  final String initialBody;
  final ValueChanged<String> onChanged;
  final String addLabel;
  final String itemHint;
  final String removeLabel;
  final bool autofocus;
  final bool private;

  @override
  State<NoteChecklist> createState() => _NoteChecklistState();
}

class _Task {
  _Task(String line) {
    setLine(line);
  }

  final text = TextEditingController();
  final focus = FocusNode();
  String indent = '';
  String mark = ' ';
  bool get done => mark != ' ';
  String get line => '$indent- [$mark] ${text.text}';

  void setLine(String line) {
    final marker = _marker.firstMatch(line);
    if (marker != null) {
      indent = marker[1]!;
      mark = marker[2]!;
      line = line.substring(marker.end);
    }
    text.value = TextEditingValue(
      text: line,
      selection: TextSelection.collapsed(offset: line.length),
    );
  }

  void dispose() {
    text.dispose();
    focus.dispose();
  }
}

class _NoteChecklistState extends State<NoteChecklist> {
  // 至少显示一个输入框。父页面自动保存、重建时不替换现有输入框。
  late final _tasks = asChecklist(widget.initialBody)
      .split('\n')
      .map(_Task.new)
      .toList();

  @override
  void dispose() {
    for (final task in _tasks) {
      task.dispose();
    }
    super.dispose();
  }

  void _emit() {
    widget.onChanged(
      [
        for (final task in _tasks)
          if (task.text.text.trim().isNotEmpty) task.line,
      ].join('\n'),
    );
  }

  void _add(int index) {
    final task = _Task('');
    setState(() => _tasks.insert(index, task));
    task.focus.requestFocus();
  }

  void _remove(int index) {
    final task = _tasks[index];
    setState(() {
      _tasks.removeAt(index);
      if (_tasks.isEmpty) _tasks.add(_Task(''));
    });
    if (task.focus.hasFocus) {
      _tasks[index.clamp(0, _tasks.length - 1)].focus.requestFocus();
    }
    task.dispose();
    _emit();
  }

  void _edit(int index, String text) {
    // 仅在粘贴 Markdown 任务或多行内容时重新拆行，正常输入不打断输入法。
    if (_lineBreak.hasMatch(text) || _marker.hasMatch(text)) {
      final lines = text.split(_lineBreak);
      final inserted = lines.skip(1).map(_Task.new).toList();
      setState(() {
        _tasks[index].setLine(lines.first);
        _tasks.insertAll(index + 1, inserted);
      });
      if (inserted.isNotEmpty) inserted.last.focus.requestFocus();
    }
    _emit();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (index, task) in _tasks.indexed)
          Row(
            key: ObjectKey(task),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Checkbox(
                value: task.done,
                activeColor: palette.main,
                checkColor: palette.onMain,
                side: BorderSide(color: palette.mutedText, width: 1.5),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(5),
                ),
                onChanged: (checked) {
                  setState(() => task.mark = checked == true ? 'x' : ' ');
                  _emit();
                },
              ),
              Expanded(
                child: TextField(
                  controller: task.text,
                  enableIMEPersonalizedLearning: !widget.private,
                  focusNode: task.focus,
                  autofocus: index == 0 && widget.autofocus,
                  maxLines: null,
                  textInputAction: TextInputAction.next,
                  onEditingComplete: () => _add(index + 1),
                  onChanged: (value) => _edit(index, value),
                  style: TextStyle(
                    fontSize: 16,
                    height: 1.5,
                    color: task.done ? palette.mutedText : palette.text,
                    decoration: task.done ? TextDecoration.lineThrough : null,
                  ),
                  decoration: InputDecoration(
                    hintText: widget.itemHint,
                    hintStyle: TextStyle(color: palette.mutedText),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
              IconButton(
                tooltip: widget.removeLabel,
                color: palette.mutedText,
                icon: const Icon(Icons.close, size: 18),
                onPressed: () => _remove(index),
              ),
            ],
          ),
        TextButton.icon(
          onPressed: () => _add(_tasks.length),
          icon: const Icon(Icons.add, size: 20),
          label: Text(widget.addLabel),
          style: TextButton.styleFrom(foregroundColor: palette.link),
        ),
      ],
    );
  }
}
