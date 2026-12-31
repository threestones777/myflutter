import 'package:intaroado/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../services/app_theme.dart';
import '../services/notes_store.dart';
import '../widgets/glass.dart';
import '../widgets/note_ui.dart';
import 'note_editor.dart';

void _openNote(BuildContext context, NotesStore store, [QuickNote? note]) {
  FocusScope.of(context).unfocus();
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => NoteEditorPage(store: store, initial: note),
    ),
  );
}

/// 个人页、完整列表和编辑器共用同一份本地数据。
class QuickNotesCard extends StatefulWidget {
  const QuickNotesCard({super.key, this.store});
  final NotesStore? store;
  @override
  State<QuickNotesCard> createState() => _QuickNotesCardState();
}

class _QuickNotesCardState extends State<QuickNotesCard> {
  late final NotesStore _store = widget.store ?? NotesStore();
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_failed) setState(() => _failed = false);
    try {
      await _store.load();
    } on Object {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    if (widget.store == null) _store.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final p = AppPalette.of(context);
    return GlassSurface(
      borderRadius: 17,
      child: ListenableBuilder(
        listenable: _store,
        builder: (context, _) {
          final recent = _store.recent;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: _failed
                          ? _load
                          : !_store.loaded
                          ? null
                          : () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => _NotesPage(store: _store),
                              ),
                            ),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 13, 0, 13),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 26,
                              child: Icon(
                                Icons.sticky_note_2_outlined,
                                color: p.accent,
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Wrap(
                                    spacing: 6,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      Text(
                                        l.quickNotes,
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w600,
                                          color: p.text,
                                        ),
                                      ),
                                      if (_store.loaded)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: p.tint,
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                          ),
                                          child: Text(
                                            l.notesCountShort(
                                              _store.activeCount,
                                            ),
                                            style: TextStyle(
                                              fontSize: 12,
                                              height: 1.2,
                                              fontWeight: FontWeight.w600,
                                              color: p.textSecondary,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                  if (recent.isEmpty)
                                    Text(
                                      _failed
                                          ? l.notesLoadFailed
                                          : l.notesQuickHint,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: p.mutedText,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            if (_store.loaded) ...[
                              Text(
                                l.notesAll,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: p.textSecondary,
                                ),
                              ),
                              Icon(
                                Icons.chevron_right_rounded,
                                color: p.mutedText,
                                size: 18,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: IconButton(
                      tooltip: _failed ? l.notesRetry : l.notesNew,
                      onPressed: _failed
                          ? _load
                          : !_store.loaded
                          ? null
                          : () => _openNote(context, _store),
                      icon: CircleAvatar(
                        radius: 15,
                        backgroundColor: p.main,
                        foregroundColor: p.onMain,
                        child: Icon(
                          _failed ? Icons.refresh : Icons.add_rounded,
                          size: 21,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              for (final note in recent) ...[
                Divider(
                  height: 1,
                  indent: 16,
                  endIndent: 16,
                  color: p.hairline,
                ),
                _NoteRow(
                  key: ValueKey(note.id),
                  note: note,
                  store: _store,
                  compact: true,
                ),
              ],
              if (recent.isNotEmpty) const SizedBox(height: 4),
            ],
          );
        },
      ),
    );
  }
}

class _NotesPage extends StatefulWidget {
  const _NotesPage({required this.store});
  final NotesStore store;

  @override
  State<_NotesPage> createState() => _NotesPageState();
}

class _NotesPageState extends State<_NotesPage> {
  final _search = TextEditingController();
  NoteFolder _folder = NoteFolder.active;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final l = AppLocalizations.of(context);
    final store = widget.store;
    return Stack(
      fit: StackFit.expand,
      children: [
        GlassBackdrop(palette: p),
        Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            systemOverlayStyle: p.backdropOverlay,
            backgroundColor: Colors.transparent,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            scrolledUnderElevation: 0,
            foregroundColor: p.onBackdrop,
            centerTitle: true,
            title: Text(
              l.quickNotes,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 18,
                color: p.onBackdrop,
              ),
            ),
          ),
          floatingActionButton: _folder != NoteFolder.active
              ? null
              : FloatingActionButton(
                  tooltip: l.notesNew,
                  onPressed: () {
                    _search.clear();
                    setState(() {});
                    _openNote(context, store);
                  },
                  child: const Icon(Icons.add_rounded),
                ),
          body: SafeArea(
            top: false,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                  child: GlassSurface(
                    borderRadius: 16,
                    shadow: false,
                    child: TextField(
                      key: const ValueKey('notes-search'),
                      controller: _search,
                      onChanged: (_) => setState(() {}),
                      textInputAction: TextInputAction.search,
                      onTapOutside: (_) => FocusScope.of(context).unfocus(),
                      decoration: InputDecoration(
                        hintText: l.notesSearch,
                        hintStyle: TextStyle(color: p.mutedText, fontSize: 14),
                        border: InputBorder.none,
                        prefixIcon: Icon(
                          Icons.search_rounded,
                          color: p.textSecondary,
                        ),
                        suffixIcon: _search.text.isEmpty
                            ? null
                            : IconButton(
                                tooltip: MaterialLocalizations.of(context)
                                    .clearButtonTooltip,
                                icon: const Icon(Icons.close_rounded),
                                onPressed: () => setState(_search.clear),
                              ),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: NoteTabs(
                    labels: [l.notesActive, l.notesArchived, l.notesTrash],
                    index: _folder.index,
                    select: (i) =>
                        setState(() => _folder = NoteFolder.values[i]),
                  ),
                ),
                if (store.unreadableCount > 0)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                    child: Text(
                      l.notesUnreadable,
                      style: TextStyle(color: p.warning),
                    ),
                  ),
                Expanded(
                  child: ListenableBuilder(
                    listenable: store,
                    builder: (context, _) {
                      final notes = store.list(
                        folder: _folder,
                        query: _search.text,
                      );
                      if (notes.isEmpty) {
                        final empty = _search.text.trim().isNotEmpty
                            ? l.notesNoMatch
                            : switch (_folder) {
                                NoteFolder.active => l.notesEmpty,
                                NoteFolder.archived => l.notesEmptyArchive,
                                NoteFolder.trash => l.notesEmptyTrash,
                              };
                        return Center(
                          child: Text(
                            empty,
                            style: TextStyle(color: p.onBackdrop),
                          ),
                        );
                      }
                      return ListView.separated(
                        key: ValueKey((_folder, _search.text)),
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        itemCount: notes.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) => GlassSurface(
                          key: ValueKey(notes[index].id),
                          blur: 0,
                          shadow: false,
                          borderRadius: 17,
                          child: _NoteRow(note: notes[index], store: store),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _NoteRow extends StatelessWidget {
  const _NoteRow({
    super.key,
    required this.note,
    required this.store,
    this.compact = false,
  });
  final QuickNote note;
  final NotesStore store;
  final bool compact;

  static final _prefix = RegExp(
    r'^\s*(?:- \[[ xX]\]\s*|#{1,6}\s+|[-*+]\s+|>\s*)',
  );
  static final _task = RegExp(r'^\s*- \[([ xX])\]', multiLine: true);
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final l = AppLocalizations.of(context);
    final lines = (note.isLocked ? '' : note.body)
        .split('\n')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .map(
          (s) => note.mode == NoteMode.text ? s : s.replaceFirst(_prefix, ''),
        );
    final hasTitle = note.title.trim().isNotEmpty;
    final title = hasTitle
        ? note.title.trim()
        : note.isLocked
        ? l.notesLocked
        : lines.firstOrNull ?? l.notesUntitled;
    final snippet = lines.skip(hasTitle ? 0 : 1).take(2).join('  ');
    final time = noteDate(note.updatedAt);
    final color = noteColor(note.color, p);
    final tasks = !note.isLocked && note.mode == NoteMode.checklist
        ? _task.allMatches(note.body).toList()
        : const <RegExpMatch>[];
    final count = tasks.where((m) => m[1] != ' ').length;
    return InkWell(
      onTap: () => _openNote(context, store, note),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          17,
          compact ? 11 : 14,
          compact ? 17 : 2,
          compact ? 11 : 14,
        ),
        child: Row(
          children: [
            Container(
              width: compact ? 8 : 4,
              height: compact ? 8 : 46,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(5),
              ),
              child: Semantics(label: noteColorName(note.color, l)),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (note.pinned && !note.trashed) ...[
                        Icon(
                          Icons.push_pin_rounded,
                          size: 15,
                          color: p.accent,
                          semanticLabel: l.notesPin,
                        ),
                        const SizedBox(width: 4),
                      ],
                      if (note.isLocked) ...[
                        Icon(
                          Icons.lock_outline_rounded,
                          size: compact ? 15 : 17,
                          color: p.textSecondary,
                          semanticLabel: hasTitle ? l.notesLocked : null,
                        ),
                        const SizedBox(width: 5),
                      ],
                      Expanded(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: p.text,
                            fontSize: compact ? 14 : 16,
                            height: 1.4,
                            fontWeight: compact
                                ? FontWeight.w500
                                : FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (!compact) ...[
                    if (snippet.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        snippet,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.35,
                          color: p.textSecondary,
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Text(
                      [
                        time,
                        if (tasks.isNotEmpty)
                          '${l.notesChecklist}  $count/${tasks.length}'
                        else if (note.mode == NoteMode.markdown)
                          'Markdown',
                      ].join('   ·   '),
                      style: TextStyle(color: p.mutedText, fontSize: 12),
                    ),
                  ],
                ],
              ),
            ),
            if (compact) ...[
              const SizedBox(width: 9),
              Text(
                tasks.isEmpty ? time : '$count/${tasks.length}',
                style: TextStyle(fontSize: 12, color: p.mutedText),
              ),
            ] else if (note.isLocked)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Icon(Icons.chevron_right_rounded, color: p.mutedText),
              )
            else
              NoteMenu(
                note: note,
                onSelected: (action) =>
                    performNoteAction(context, store, note, action),
              ),
          ],
        ),
      ),
    );
  }
}
