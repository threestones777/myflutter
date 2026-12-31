import 'dart:async';

import 'package:intaroado/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../services/app_theme.dart';
import '../services/note_privacy.dart';
import '../services/notes_store.dart';
import '../widgets/note_checklist.dart';
import '../widgets/note_markdown.dart';
import '../widgets/note_ui.dart';
import '../widgets/note_password_dialog.dart';

class NoteEditorPage extends StatefulWidget {
  const NoteEditorPage({super.key, required this.store, this.initial});
  final NotesStore store;
  final QuickNote? initial;

  @override
  State<NoteEditorPage> createState() => _NoteEditorPageState();
}

class _NoteEditorPageState extends State<NoteEditorPage> {
  late QuickNote _note = widget.initial ?? QuickNote.draft();
  late final _body = TextEditingController(text: _note.body);
  late bool _preview = _note.mode == NoteMode.markdown && _note.body.isNotEmpty;
  late final AppLifecycleListener _lifecycle;
  NoteSession? _session;
  int _backgroundEpoch = 0;
  bool _covered = false;
  bool _locking = false;
  bool _passwordOpen = false;
  bool get _locked => _covered || _note.isLocked;
  Timer? _debounce;
  Future<bool>? _pending;
  int _revision = 0;
  int _saved = 0;
  bool _failed = false;
  bool _closing = false;
  bool get _dirty => _saved != _revision;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onInactive: _onInactive);
    if (_note.isLocked) {
      NotePrivacy.setPrivate(this, true);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _backgroundEpoch == 0) unawaited(_unlock(initial: true));
      });
    }
  }

  void _onInactive() {
    ++_backgroundEpoch;
    if (_session != null || _passwordOpen) {
      FocusScope.of(context).unfocus();
      setState(() => _covered = true);
      if (!_passwordOpen) unawaited(_relock());
    } else if (!_locked) {
      unawaited(_flush());
    }
  }

  // 立即移除标题、正文和预览组件，等待尚未落盘的内容加密写入后再释放会话。
  Future<void> _relock() async {
    if (_locking || _session == null) return;
    setState(() => _locking = true);
    final saved = await _flush();
    if (!mounted) return;
    _session?.dispose();
    _session = null;
    _body.clear();
    setState(() {
      // 写入失败时保留最后一次输入，重新验证密码后可重试保存。
      if (saved) _note = widget.store.find(_note.id) ?? _note;
      _locking = false;
    });
  }

  Future<void> _unlock({bool initial = false}) async {
    if (_passwordOpen || _locking || !_locked) return;
    var epoch = _backgroundEpoch;
    _passwordOpen = true;
    NoteSession? opened;
    QuickNote? content;
    try {
      final success = await showNotePasswordDialog(
        context,
        action: NotePasswordAction.unlock,
        submit: (password, _) async {
          epoch = _backgroundEpoch;
          opened?.dispose();
          opened = await widget.store.unlock(_note.id, password);
          content = opened!.read();
        },
      );
      if (!mounted || epoch != _backgroundEpoch) return;
      if (!success || content == null) {
        if (initial) Navigator.of(context).pop();
        return;
      }
      final plain = _dirty ? _note : content!;
      _body.text = plain.body;
      setState(() {
        _note = plain;
        _preview = plain.mode == NoteMode.markdown && plain.body.isNotEmpty;
        _session = opened;
        opened = null;
        _covered = false;
      });
    } finally {
      opened?.dispose();
      _passwordOpen = false;
    }
  }

  Future<void> _password(NotePasswordAction action) async {
    if (_passwordOpen || _closing || _locked || _note.trashed) return;
    FocusScope.of(context).unfocus();
    _debounce?.cancel();
    _passwordOpen = true;
    setState(() => _closing = true);
    try {
      if (action == NotePasswordAction.set) {
        // 不为设置密码强制额外写一份明文草稿。
        await _pending;
      } else if (!await _flush()) {
        return;
      }
      if (!mounted || _covered) return;
      await showNotePasswordDialog(
        context,
        action: action,
        submit: (current, next) async {
          if (_covered) throw StateError('Note is locked');
          final store = widget.store;
          NoteSession? replacement;
          switch (action) {
            case NotePasswordAction.set:
              replacement = await store.setPassword(_note, next);
            case NotePasswordAction.change:
              replacement = await store.changePassword(_note.id, current, next);
            case NotePasswordAction.remove:
              await store.removePassword(_note.id, current);
            case NotePasswordAction.unlock:
              throw StateError('Unexpected password action');
          }
          if (!mounted) {
            replacement?.dispose();
            return;
          }
          _session?.dispose();
          NotePrivacy.setPrivate(this, replacement != null);
          setState(() {
            _session = replacement;
            _saved = _revision;
            _failed = false;
          });
        },
      );
    } finally {
      _passwordOpen = false;
      if (mounted) {
        setState(() => _closing = false);
        if (_session == null) {
          setState(() => _covered = false);
          if (_dirty) unawaited(_flush());
        } else if (_covered) {
          unawaited(_relock());
        }
      }
    }
  }

  @override
  void dispose() {
    NotePrivacy.setPrivate(this, false);
    _session?.dispose();
    _lifecycle.dispose();
    _debounce?.cancel();
    _body.dispose();
    super.dispose();
  }

  void _edit(QuickNote next) {
    if (_closing || _locked || _note.trashed) return;
    setState(() {
      _note = next;
      _failed = false;
      _revision++;
    });
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), _flush);
  }

  Future<bool> _flush() {
    _debounce?.cancel();
    return _pending ??= _persist().whenComplete(() => _pending = null);
  }

  // 保存过程中仍可编辑。上一版落盘后只补写最新版本，再允许离开编辑器。
  Future<bool> _persist() async {
    try {
      while (_dirty) {
        final revision = _revision;
        await widget.store.save(_note, session: _session);
        _saved = revision;
      }
      if (mounted) setState(() => _failed = false);
      return true;
    } on Object {
      if (mounted) setState(() => _failed = true);
      return false;
    }
  }

  Future<void> _finish([NoteAction? action]) async {
    if (_closing || _locked) return;
    final passwordAction = switch (action) {
      NoteAction.setPassword => NotePasswordAction.set,
      NoteAction.changePassword => NotePasswordAction.change,
      NoteAction.removePassword => NotePasswordAction.remove,
      _ => null,
    };
    if (passwordAction != null) return _password(passwordAction);
    setState(() => _closing = true);
    try {
      final ok = await _flush();
      if (!mounted || _locked) return;
      if (!ok) {
        if (action != null) return;
        final l = AppLocalizations.of(context);
        final p = AppPalette.of(context);
        final discard = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: Text(l.notesSaveFailed),
            content: Text(l.notesUnsaved),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(c, true),
                child: Text(l.notesDiscard, style: TextStyle(color: p.danger)),
              ),
              TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: Text(
                  l.notesKeepEditing,
                  style: TextStyle(color: p.text),
                ),
              ),
            ],
          ),
        );
        if (discard != true || !mounted) return;
      }
      if (action != null) {
        final latest = widget.store.find(_note.id) ?? _note;
        final changed = await performNoteAction(
          context,
          widget.store,
          latest.isLocked
              ? _note.copyWith(updatedAt: latest.updatedAt)
              : latest,
          action,
          session: _session,
        );
        if (!changed || !mounted) return;
      }
      Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _closing = false);
    }
  }

  Future<void> _color() async {
    final index = await pickNoteColor(context, _note.color);
    if (mounted && index != null && index != _note.color) {
      _edit(_note.copyWith(color: index));
    }
  }

  void _setMode(int index) {
    final mode = NoteMode.values[index];
    if (mode == _note.mode) return;
    FocusScope.of(context).unfocus();
    final source = mode == NoteMode.checklist
        ? asChecklist(_note.body)
        : _note.body;
    if (_body.text != source) _body.text = source;
    _preview = false;
    _edit(_note.copyWith(mode: mode, body: source));
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final p = AppPalette.of(context);
    if (_locked) {
      return PopScope<void>(
        canPop: !_locking && !_dirty,
        child: Scaffold(
          backgroundColor: p.bg,
          appBar: AppBar(
            backgroundColor: p.bg,
            foregroundColor: p.text,
            systemOverlayStyle: p.backdropOverlay,
          ),
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.lock_outline_rounded, color: p.main, size: 40),
                const SizedBox(height: 12),
                Text(
                  l.notesLocked,
                  style: TextStyle(
                    color: p.text,
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 20),
                FilledButton(
                  key: const ValueKey('note-unlock'),
                  onPressed: _locking ? null : () => _unlock(),
                  child: Text(l.notesUnlock),
                ),
              ],
            ),
          ),
        ),
      );
    }
    final saved = widget.store.find(_note.id);
    final readOnly = _note.trashed;
    final paper = Color.lerp(
      p.bg,
      noteColor(_note.color, p),
      _note.color == 0
          ? 0
          : p.isDark
          ? 0.09
          : 0.075,
    )!;
    final status = readOnly
        ? l.notesTrash
        : _dirty
        ? l.notesSaving
        : _saved > 0 && saved != null
        ? l.notesAutoSaved
        : saved == null
        ? l.notesNew
        : _note.archived
        ? l.notesArchived
        : l.notesEdit;

    return PopScope<void>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _finish();
      },
      child: Scaffold(
        backgroundColor: paper,
        appBar: AppBar(
          foregroundColor: p.text,
          backgroundColor: paper,
          systemOverlayStyle: AppPalette.overlayFor(paper),
          leading: BackButton(onPressed: () => _finish()),
          titleSpacing: 0,
          title: Text(
            status,
            style: TextStyle(fontSize: 14, color: p.textSecondary),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          actions: [
            if (_session != null)
              IconButton(
                key: const ValueKey('note-lock-now'),
                tooltip: l.notesLockNow,
                onPressed: _closing ? null : () => _finish(),
                icon: Icon(Icons.lock_rounded, color: p.main),
              ),
            if (!readOnly) ...[
              IconButton(
                tooltip: _note.pinned ? l.notesUnpin : l.notesPin,
                onPressed: () => _edit(_note.copyWith(pinned: !_note.pinned)),
                icon: Icon(
                  _note.pinned
                      ? Icons.push_pin_rounded
                      : Icons.push_pin_outlined,
                  color: _note.pinned ? p.accent : p.text,
                ),
              ),
              IconButton(
                tooltip: l.notesColor,
                onPressed: _color,
                icon: Icon(
                  _note.color == 0 ? Icons.palette_outlined : Icons.palette,
                  color: _note.color == 0 ? p.text : noteColor(_note.color, p),
                ),
              ),
            ],
            NoteMenu(
              note: _note,
              inEditor: true,
              protected: _session != null,
              canChange: saved != null || !_note.isEmpty,
              onSelected: _finish,
            ),
          ],
        ),
        body: AbsorbPointer(
          absorbing: _closing,
          child: SafeArea(
            top: false,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              children: [
                if (_failed)
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l.notesSaveFailed,
                          style: TextStyle(color: p.danger),
                        ),
                      ),
                      TextButton(
                        onPressed: _flush,
                        child: Text(
                          l.notesRetry,
                          style: TextStyle(color: p.link),
                        ),
                      ),
                    ],
                  ),
                if (!readOnly)
                  Row(
                    children: [
                      Expanded(
                        child: NoteTabs(
                          labels: [l.notesText, 'Markdown', l.notesChecklist],
                          index: _note.mode.index,
                          select: _setMode,
                        ),
                      ),
                      if (_note.mode == NoteMode.markdown)
                        IconButton(
                          tooltip: _preview ? l.notesSource : l.notesPreview,
                          onPressed: () {
                            FocusScope.of(context).unfocus();
                            setState(() => _preview = !_preview);
                          },
                          icon: Icon(
                            _preview
                                ? Icons.edit_outlined
                                : Icons.visibility_outlined,
                            color: p.text,
                          ),
                        ),
                    ],
                  ),
                const SizedBox(height: 14),
                TextFormField(
                  key: const ValueKey('note-title'),
                  initialValue: _note.title,
                  enableIMEPersonalizedLearning: _session == null,
                  readOnly: readOnly,
                  textInputAction: TextInputAction.next,
                  onChanged: (text) => _edit(_note.copyWith(title: text)),
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 24,
                    color: p.text,
                    height: 1.4,
                  ),
                  decoration: InputDecoration(
                    hintText: readOnly ? l.notesUntitled : l.notesTitle,
                    hintStyle: TextStyle(color: p.mutedText),
                    border: InputBorder.none,
                  ),
                ),
                Divider(height: 1, color: p.hairline),
                const SizedBox(height: 12),
                if (_preview)
                  SelectionArea(child: NoteMarkdown(source: _note.body))
                else if (_note.mode == NoteMode.checklist && !readOnly)
                  NoteChecklist(
                    initialBody: _note.body,
                    private: _session != null,
                    onChanged: (body) => _edit(_note.copyWith(body: body)),
                    addLabel: l.notesAddTask,
                    itemHint: l.notesTaskHint,
                    removeLabel: l.notesRemoveTask,
                    autofocus: _note.body.isEmpty,
                  )
                else
                  TextField(
                    key: const ValueKey('note-body'),
                    controller: _body,
                    enableIMEPersonalizedLearning: _session == null,
                    autofocus: widget.initial == null && !_preview,
                    readOnly: readOnly,
                    keyboardType: TextInputType.multiline,
                    minLines: 10,
                    maxLines: null,
                    onChanged: (text) => _edit(_note.copyWith(body: text)),
                    style: TextStyle(fontSize: 17, height: 1.65, color: p.text),
                    decoration: InputDecoration(
                      isCollapsed: true,
                      border: InputBorder.none,
                      hintText: readOnly
                          ? null
                          : _note.mode == NoteMode.markdown
                          ? l.notesMarkdownHint
                          : l.notesHint,
                      hintStyle: TextStyle(color: p.mutedText),
                    ),
                  ),
              ],
            ),
          ),
        ),
        bottomNavigationBar: readOnly
            ? SafeArea(
                minimum: const EdgeInsets.fromLTRB(20, 12, 20, 14),
                child: FilledButton.icon(
                  onPressed: () => _finish(NoteAction.restore),
                  icon: const Icon(Icons.restore_rounded),
                  label: Text(l.notesRestore),
                ),
              )
            : null,
      ),
    );
  }
}
