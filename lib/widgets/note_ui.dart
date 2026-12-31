import 'package:intaroado/l10n/app_localizations.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../services/app_theme.dart';
import '../services/notes_store.dart';
import 'app_toast.dart';
import 'note_password_dialog.dart';

const _swatches = [
  Colors.transparent,
  Color(0xFFDB6657),
  Color(0xFFE6AA32),
  Color(0xFF41A280),
  Color(0xFF5591CE),
  Color(0xFFA17ACB),
];

Color noteColor(int index, AppPalette palette) =>
    index == 0 ? palette.mutedText : _swatches[index];

String noteColorName(int index, AppLocalizations l) => [
  l.notesNone,
  l.notesRed,
  l.notesYellow,
  l.notesGreen,
  l.notesBlue,
  l.notesPurple,
][index];

String noteDate(DateTime time, {bool full = false}) {
  final now = DateTime.now();
  final local = time.toLocal();
  final pattern = full
      ? 'yyyy-MM-dd HH:mm'
      : DateUtils.isSameDay(local, now)
      ? 'HH:mm'
      : local.year == now.year
      ? 'MM-dd'
      : 'yyyy-MM-dd';
  return DateFormat(pattern).format(local);
}

class NoteTabs extends StatelessWidget {
  const NoteTabs({
    super.key,
    required this.labels,
    required this.index,
    required this.select,
  });
  final List<String> labels;
  final int index;
  final ValueChanged<int> select;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Material(
      color: p.tint,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Row(
          children: [
            for (final (i, label) in labels.indexed)
              Expanded(
                child: Semantics(
                  selected: index == i,
                  button: true,
                  child: Material(
                    color: index == i ? p.main : Colors.transparent,
                    borderRadius: BorderRadius.circular(11),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(11),
                      onTap: () => select(i),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 10,
                          horizontal: 3,
                        ),
                        child: Text(
                          label,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: index == i ? p.onMain : p.textSecondary,
                            fontWeight: index == i
                                ? FontWeight.w600
                                : FontWeight.w500,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

Future<int?> pickNoteColor(BuildContext context, int current) {
  final l = AppLocalizations.of(context);
  final p = AppPalette.of(context);
  return showModalBottomSheet<int>(
    context: context,
    backgroundColor: p.bg,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              l.notesColor,
              style: TextStyle(
                color: p.text,
                fontSize: 17,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 4,
              runSpacing: 6,
              alignment: WrapAlignment.center,
              children: [
                for (var i = 0; i < _swatches.length; i++)
                  Semantics(
                    selected: i == current,
                    child: IconButton(
                      tooltip: noteColorName(i, l),
                      onPressed: () => Navigator.of(context).pop(i),
                      icon: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: _swatches[i],
                          border: i == 0 ? Border.all(color: p.outline) : null,
                        ),
                        child: i == current
                            ? Icon(
                                Icons.check_rounded,
                                color: i == 0 ? p.text : Colors.white,
                                size: 21,
                              )
                            : i == 0
                            ? Icon(Icons.block, size: 20, color: p.mutedText)
                            : null,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

enum NoteAction {
  pin,
  archive,
  trash,
  restore,
  purge,
  details,
  setPassword,
  changePassword,
  removePassword,
}

class NoteMenu extends StatelessWidget {
  const NoteMenu({
    super.key,
    required this.note,
    required this.onSelected,
    this.inEditor = false,
    this.protected = false,
    this.canChange = true,
  });
  final QuickNote note;
  final ValueChanged<NoteAction> onSelected;
  final bool inEditor;
  final bool protected;
  final bool canChange;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final p = AppPalette.of(context);
    PopupMenuItem<NoteAction> entry(
      NoteAction action,
      IconData icon,
      String label, {
      bool danger = false,
    }) {
      final color = danger ? p.danger : p.text;
      return PopupMenuItem(
        value: action,
        child: Row(
          children: [
            Icon(icon, size: 19, color: color),
            const SizedBox(width: 12),
            Flexible(
              child: Text(label, style: TextStyle(color: color, fontSize: 14)),
            ),
          ],
        ),
      );
    }

    return PopupMenuButton<NoteAction>(
      tooltip: l.notesActions,
      color: p.surface,
      icon: Icon(Icons.more_horiz_rounded, color: p.textSecondary),
      onSelected: onSelected,
      itemBuilder: (_) => [
        if (!note.trashed) ...[
          if (protected) ...[
            entry(
              NoteAction.changePassword,
              Icons.password_rounded,
              l.notesChangePassword,
            ),
            entry(
              NoteAction.removePassword,
              Icons.lock_open_rounded,
              l.notesRemovePassword,
            ),
          ] else
            entry(
              NoteAction.setPassword,
              Icons.lock_outline_rounded,
              l.notesSetPassword,
            ),
        ],
        if (note.trashed) ...[
          entry(NoteAction.restore, Icons.restore_outlined, l.notesRestore),
          entry(
            NoteAction.purge,
            Icons.delete_forever_outlined,
            l.notesPurge,
            danger: true,
          ),
        ] else if (canChange) ...[
          if (!inEditor)
            entry(
              NoteAction.pin,
              note.pinned ? Icons.push_pin : Icons.push_pin_outlined,
              note.pinned ? l.notesUnpin : l.notesPin,
            ),
          entry(
            NoteAction.archive,
            note.archived ? Icons.unarchive_outlined : Icons.archive_outlined,
            note.archived ? l.notesUnarchive : l.notesArchive,
          ),
          entry(
            NoteAction.trash,
            Icons.delete_outline,
            l.notesToTrash,
            danger: true,
          ),
        ],
        if (inEditor)
          entry(NoteAction.details, Icons.info_outline, l.notesDetails),
      ],
    );
  }
}

Future<bool> performNoteAction(
  BuildContext context,
  NotesStore store,
  QuickNote note,
  NoteAction action, {
  NoteSession? session,
}) async {
  final l = AppLocalizations.of(context);
  final p = AppPalette.of(context);
  if (action == NoteAction.setPassword) {
    return showNotePasswordDialog(
      context,
      action: NotePasswordAction.set,
      submit: (_, next) async {
        final session = await store.setPassword(note, next);
        session.dispose();
      },
    );
  }
  if (action == NoteAction.details) {
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l.notesDetails),
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (label, value) in [
              (l.notesCreated, note.createdAt),
              (l.notesModified, note.updatedAt),
            ]) ...[
              Text(label, style: TextStyle(fontSize: 12, color: p.mutedText)),
              const SizedBox(height: 3),
              Text(
                noteDate(value, full: true),
                style: TextStyle(color: p.text, fontSize: 16),
              ),
              const SizedBox(height: 10),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: Text(l.notesDone, style: TextStyle(color: p.link)),
          ),
        ],
      ),
    );
    return false;
  }
  if (action == NoteAction.purge) {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l.notesConfirmPurge),
        content: Text(l.notesPurgeHint),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(l.cancel, style: TextStyle(color: p.text)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: p.solidDanger,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(c, true),
            child: Text(l.notesPurge),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return false;
  }
  try {
    switch (action) {
      case NoteAction.pin:
        await store.save(note.copyWith(pinned: !note.pinned), session: session);
      case NoteAction.archive:
        await store.save(
          note.copyWith(archived: !note.archived),
          session: session,
        );
      case NoteAction.trash:
        await store.save(note.copyWith(trashed: true), session: session);
      case NoteAction.restore:
        await store.save(note.copyWith(trashed: false), session: session);
      case NoteAction.purge:
        await store.purge(note.id, session: session);
      case NoteAction.details:
      case NoteAction.setPassword:
      case NoteAction.changePassword:
      case NoteAction.removePassword:
        return false;
    }
    if (context.mounted &&
        (action == NoteAction.trash || action == NoteAction.restore)) {
      AppToast.show(
        context,
        action == NoteAction.trash ? l.notesTrashed : l.notesRestored,
      );
    }
    return true;
  } on Object {
    if (context.mounted) AppToast.show(context, l.notesSaveFailed);
    return false;
  }
}
