import 'package:intaroado/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../services/app_theme.dart';
import '../services/note_cipher.dart';
import '../services/note_privacy.dart';

enum NotePasswordAction { set, unlock, change, remove }

Future<bool> showNotePasswordDialog(
  BuildContext context, {
  required NotePasswordAction action,
  required Future<void> Function(String current, String next) submit,
}) async {
  return await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _NotePasswordDialog(action: action, submit: submit),
      ) ??
      false;
}

class _NotePasswordDialog extends StatefulWidget {
  const _NotePasswordDialog({required this.action, required this.submit});

  final NotePasswordAction action;
  final Future<void> Function(String current, String next) submit;

  @override
  State<_NotePasswordDialog> createState() => _NotePasswordDialogState();
}

class _NotePasswordDialogState extends State<_NotePasswordDialog> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  late final AppLifecycleListener _lifecycle;
  TextEditingController? _visible;
  TextEditingController? _invalid;
  String? _error;
  bool _busy = false;

  bool get _needsCurrent => widget.action != NotePasswordAction.set;
  bool get _needsNew =>
      widget.action == NotePasswordAction.set ||
      widget.action == NotePasswordAction.change;

  @override
  void initState() {
    super.initState();
    NotePrivacy.setPrivate(this, true);
    _lifecycle = AppLifecycleListener(
      onInactive: () {
        if (_visible != null) setState(() => _visible = null);
        if (!_busy &&
            widget.action != NotePasswordAction.unlock &&
            ModalRoute.of(context)?.isCurrent == true) {
          Navigator.pop(context, false);
        }
      },
      onHide: () {
        _current.clear();
        _next.clear();
        _confirm.clear();
      },
    );
  }

  @override
  void dispose() {
    NotePrivacy.setPrivate(this, false);
    _lifecycle.dispose();
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _fail(String message, [TextEditingController? field]) {
    setState(() {
      _busy = false;
      _invalid = field;
      _error = message;
    });
  }

  Future<void> _submit() async {
    if (_busy) return;
    final l = AppLocalizations.of(context);
    if (_needsCurrent && _current.text.trim().isEmpty) {
      return _fail(l.notesPasswordRequired, _current);
    }
    if (_needsNew) {
      if (_next.text.trim().isEmpty) {
        return _fail(l.notesPasswordRequired, _next);
      }
      if (_next.text.runes.length < 8) {
        return _fail(l.backupSecurityMinLength, _next);
      }
      if (_next.text != _confirm.text) {
        return _fail(l.backupSecurityMismatch, _confirm);
      }
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _visible = null;
      _error = null;
    });
    try {
      await widget.submit(_current.text, _next.text);
      if (mounted) Navigator.pop(context, true);
    } on NoteAuthenticationException {
      if (!mounted) return;
      _current.clear();
      _fail(l.notesPasswordIncorrect, _current);
    } on Object {
      if (!mounted) return;
      _fail(
        widget.action == NotePasswordAction.unlock
            ? l.notesUnlockFailed
            : l.notesSaveFailed,
      );
    }
  }

  Widget _field(
    TextEditingController controller,
    String name,
    String label, {
    bool first = false,
    bool last = false,
  }) {
    final p = AppPalette.of(context);
    final l = AppLocalizations.of(context);
    final shown = _visible == controller;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: p.outline),
    );
    return TextField(
      key: ValueKey('note-password-$name'),
      controller: controller,
      autofocus: first,
      enabled: !_busy,
      obscureText: !shown,
      keyboardType: TextInputType.visiblePassword,
      autocorrect: false,
      enableSuggestions: false,
      enableIMEPersonalizedLearning: false,
      smartDashesType: SmartDashesType.disabled,
      smartQuotesType: SmartQuotesType.disabled,
      autofillHints: null,
      textInputAction: last ? TextInputAction.done : TextInputAction.next,
      onSubmitted: last ? (_) => _submit() : null,
      onChanged: (_) {
        if (_error != null) setState(() => _error = null);
      },
      style: TextStyle(color: p.text, fontSize: 16),
      decoration: InputDecoration(
        labelText: label,
        filled: true,
        fillColor: p.field,
        border: border,
        enabledBorder: border,
        focusedBorder: border.copyWith(borderSide: BorderSide(color: p.main)),
        errorText: _invalid == controller ? _error : null,
        errorMaxLines: 3,
        suffixIcon: ExcludeFocus(
          child: IconButton(
            tooltip: shown ? l.backupSecurityHide : l.backupSecurityShow,
            icon: Icon(
              shown ? Icons.visibility_off_outlined : Icons.visibility_outlined,
              color: p.mutedText,
              size: 20,
            ),
            onPressed: _busy
                ? null
                : () => setState(() => _visible = shown ? null : controller),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final p = AppPalette.of(context);
    final removing = widget.action == NotePasswordAction.remove;
    final unlocking = widget.action == NotePasswordAction.unlock;
    final title = switch (widget.action) {
      NotePasswordAction.set => l.notesSetPassword,
      NotePasswordAction.change => l.notesChangePassword,
      NotePasswordAction.remove => l.notesRemovePassword,
      NotePasswordAction.unlock => l.notesUnlockTitle,
    };
    return PopScope<bool>(
      canPop: !_busy,
      child: AlertDialog(
        scrollable: true,
        backgroundColor: p.surface,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
        title: Row(
          children: [
            Icon(
              removing ? Icons.lock_open_rounded : Icons.lock_outline_rounded,
              color: removing ? p.danger : p.link,
              size: 22,
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(title)),
          ],
        ),
        contentPadding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
        content: SizedBox(
          width: 320,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!unlocking) ...[
                Text(
                  removing
                      ? l.notesRemovePasswordNotice
                      : l.notesPasswordNotice,
                  style: TextStyle(
                    color: p.textSecondary,
                    fontSize: 13,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 16),
              ],
              if (_needsCurrent)
                _field(
                  _current,
                  'current',
                  unlocking ? l.notesPassword : l.notesPasswordCurrent,
                  first: true,
                  last: !_needsNew,
                ),
              if (_needsNew) ...[
                if (_needsCurrent) const SizedBox(height: 16),
                _field(_next, 'new', l.notesPasswordNew, first: !_needsCurrent),
                const SizedBox(height: 16),
                _field(_confirm, 'confirm', l.backupSecurityRepeat, last: true),
              ],
              if (_invalid == null && _error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(_error!, style: TextStyle(color: p.danger)),
                ),
            ],
          ),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 6, 20, 14),
        actions: [
          TextButton(
            onPressed: _busy ? null : () => Navigator.pop(context, false),
            style: TextButton.styleFrom(foregroundColor: p.textSecondary),
            child: Text(l.cancel),
          ),
          FilledButton(
            key: const ValueKey('note-password-submit'),
            onPressed: _busy ? null : _submit,
            style: FilledButton.styleFrom(
              backgroundColor: removing ? p.solidDanger : p.main,
              foregroundColor: removing ? Colors.white : p.onMain,
            ),
            child: _busy
                ? SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: p.text,
                    ),
                  )
                : Text(unlocking ? l.notesUnlock : l.confirm),
          ),
        ],
      ),
    );
  }
}
