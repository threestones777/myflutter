import 'package:intaroado/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../services/app_theme.dart';
import '../widgets/sheet_frame.dart';

enum BackupSecurityAction { enable, disable, change, forget }

class BackupPasswordInput {
  const BackupPasswordInput({required this.password, required this.remember});

  final String password;
  final bool remember;
}

Future<T?> _showSheet<T>(BuildContext context, WidgetBuilder builder) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.42),
    builder: (c) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(c).bottom),
      child: SingleChildScrollView(child: builder(c)),
    ),
  );
}

Future<BackupSecurityAction?> showBackupSecurity(
  BuildContext context, {
  required bool enabled,
  required bool remembered,
}) {
  return _showSheet<BackupSecurityAction>(context, (c) {
    final l = AppLocalizations.of(c);
    final p = AppPalette.of(c);

    Future<void> confirm(BackupSecurityAction action) async {
      final disable = action == BackupSecurityAction.disable;
      final confirmed = await showDialog<bool>(
        context: c,
        builder: (dialog) => AlertDialog(
          scrollable: true,
          title: Text(
            disable ? l.backupSecurityDisable : l.backupSecurityForget,
          ),
          content: Text(
            disable
                ? l.backupSecurityDisableNotice
                : l.backupSecurityForgetNotice,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: Text(l.cancel),
            ),
            FilledButton(
              key: const ValueKey('backup-security-confirm'),
              style: FilledButton.styleFrom(
                backgroundColor: p.solidDanger,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(dialog, true),
              child: Text(l.confirm),
            ),
          ],
        ),
      );
      if (confirmed == true && c.mounted) Navigator.pop(c, action);
    }

    return SheetFrame(
      title: l.backupSecurityTitle,
      description: l.backupSecurityNotice,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SwitchListTile(
            key: const ValueKey('backup-security-encryption'),
            value: enabled,
            title: Text(l.backupSecurityEncryption),
            onChanged: (value) {
              if (value) {
                Navigator.pop(c, BackupSecurityAction.enable);
              } else {
                confirm(BackupSecurityAction.disable);
              }
            },
          ),
          ListTile(
            title: Text(l.backupSecurityRemember),
            trailing: Text(
              remembered
                  ? l.backupSecurityRemembered
                  : l.backupSecurityNotRemembered,
              style: TextStyle(color: p.mutedText),
            ),
          ),
          if (enabled)
            ListTile(
              key: const ValueKey('backup-security-change'),
              title: Text(
                remembered ? l.backupSecurityChange : l.backupSecuritySet,
              ),
              trailing: const Icon(Icons.chevron_right, size: 20),
              onTap: () => Navigator.pop(c, BackupSecurityAction.change),
            ),
          if (remembered)
            ListTile(
              key: const ValueKey('backup-security-forget'),
              title: Text(l.backupSecurityForget),
              textColor: p.danger,
              trailing: Icon(Icons.delete_outline, color: p.danger, size: 20),
              onTap: () => confirm(BackupSecurityAction.forget),
            ),
        ],
      ),
    );
  });
}

Future<BackupPasswordInput?> promptBackupPassword(
  BuildContext context, {
  required bool confirm,
  bool incorrect = false,
  bool remember = false,
  bool changing = false,
}) {
  return _showSheet<BackupPasswordInput>(
    context,
    (_) => _PasswordSheet(
      confirm: confirm,
      incorrect: incorrect,
      remember: remember,
      changing: changing,
    ),
  );
}

class _PasswordSheet extends StatefulWidget {
  const _PasswordSheet({
    required this.confirm,
    required this.incorrect,
    required this.remember,
    required this.changing,
  });

  final bool confirm;
  final bool incorrect;
  final bool remember;
  final bool changing;

  @override
  State<_PasswordSheet> createState() => _PasswordSheetState();
}

class _PasswordSheetState extends State<_PasswordSheet> {
  final _password = TextEditingController();
  final _repeat = TextEditingController();
  late bool _remember = widget.remember || widget.changing;
  bool _visible = false;
  bool _edited = false;
  String? _error;
  String? _mismatch;

  @override
  void dispose() {
    _password.dispose();
    _repeat.dispose();
    super.dispose();
  }

  void _submit() {
    final l = AppLocalizations.of(context);
    final password = _password.text;
    if (password.trim().isEmpty) {
      setState(() => _error = l.backupSecurityRequired);
    } else if (widget.confirm && password.characters.length < 8) {
      setState(() => _error = l.backupSecurityMinLength);
    } else if (widget.confirm && password != _repeat.text) {
      setState(() => _mismatch = l.backupSecurityMismatch);
    } else {
      Navigator.pop(
        context,
        BackupPasswordInput(password: password, remember: _remember),
      );
    }
  }

  Widget _field({bool repeat = false}) {
    final l = AppLocalizations.of(context);
    final p = AppPalette.of(context);
    final more = !repeat && widget.confirm;
    final retry = widget.incorrect && !_edited;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: p.hairline),
    );
    return TextField(
      key: ValueKey(repeat ? 'backup-password-confirm' : 'backup-password'),
      controller: repeat ? _repeat : _password,
      autofocus: !repeat,
      obscureText: !_visible,
      keyboardType: TextInputType.visiblePassword,
      autocorrect: false,
      enableSuggestions: false,
      enableIMEPersonalizedLearning: false,
      smartDashesType: SmartDashesType.disabled,
      smartQuotesType: SmartQuotesType.disabled,
      autofillHints: null,
      textInputAction: more ? TextInputAction.next : TextInputAction.done,
      onSubmitted: more ? null : (_) => _submit(),
      onChanged: (_) {
        if (retry || _error != null || _mismatch != null) {
          setState(() {
            _edited = true;
            _error = _mismatch = null;
          });
        }
      },
      decoration: InputDecoration(
        labelText: repeat ? l.backupSecurityRepeat : l.backupSecurityPassword,
        errorText: repeat
            ? _mismatch
            : _error ?? (retry ? l.backupSecurityIncorrect : null),
        errorMaxLines: 3,
        helperText: more && _error == null ? l.backupSecurityMinLength : null,
        helperMaxLines: 2,
        filled: true,
        fillColor: p.field,
        border: border,
        enabledBorder: border,
        focusedBorder: border.copyWith(borderSide: BorderSide(color: p.accent)),
        suffixIcon: repeat
            ? null
            : IconButton(
                key: const ValueKey('backup-password-visibility'),
                tooltip: _visible ? l.backupSecurityHide : l.backupSecurityShow,
                icon: Icon(
                  _visible
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                ),
                onPressed: () => setState(() => _visible = !_visible),
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return SheetFrame(
      title: !widget.confirm
          ? l.backupSecurityUnlock
          : widget.changing
          ? l.backupSecurityChange
          : l.backupSecuritySet,
      description: !widget.confirm
          ? l.backupSecurityUnlockNotice
          : widget.changing
          ? l.backupSecurityChangeNotice
          : l.backupSecurityNotice,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _field(),
            if (widget.confirm) ...[
              const SizedBox(height: 12),
              _field(repeat: true),
            ],
            CheckboxListTile(
              key: const ValueKey('backup-password-remember'),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(
                l.backupSecurityRemember,
                style: const TextStyle(fontSize: 14),
              ),
              value: _remember,
              onChanged: widget.changing
                  ? null
                  : (v) => setState(() => _remember = v!),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    key: const ValueKey('backup-password-cancel'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppPalette.of(context).text,
                    ),
                    onPressed: () => Navigator.pop(context),
                    child: Text(l.cancel),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    key: const ValueKey('backup-password-submit'),
                    onPressed: _submit,
                    child: Text(
                      widget.confirm ? l.confirm : l.backupSecurityUnlock,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
