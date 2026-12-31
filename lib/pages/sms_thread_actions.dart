import 'package:flutter/services.dart';
import 'package:intaroado/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../services/app_theme.dart';
import '../services/call_blocker_service.dart';
import '../services/phone_sms_service.dart';
import '../widgets/app_toast.dart';
import 'call_blocker.dart';
import 'contacts.dart';

enum _ThreadAction { create, update, edit, block, unblock, delete }

class SmsThreadActions extends StatefulWidget {
  const SmsThreadActions({
    super.key,
    required this.address,
    required this.contactName,
    required this.loadingContact,
    required this.onContactSaved,
    required this.onDelete,
  });

  final String address;
  final String contactName;
  final bool loadingContact;
  final Future<void> Function() onContactSaved;
  final VoidCallback? onDelete;

  @override
  State<SmsThreadActions> createState() => _SmsThreadActionsState();
}

class _SmsThreadActionsState extends State<SmsThreadActions> {
  static const _blocker = CallBlockerService();
  static const _phone = PhoneSmsService();
  bool _blocked = false;
  bool _busy = false;

  String? get _number => normalizeSmsSender(widget.address);
  bool get _hasContact => widget.contactName.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _loadBlockState();
  }

  Future<void> _loadBlockState() async {
    if (widget.loadingContact || _hasContact) return;
    final number = _number;
    if (number == null || !CallBlockerService.isSupportedPlatform) return;
    try {
      final state = await _blocker.getState();
      if (mounted) {
        setState(() => _blocked = state.exactNumbers.contains(number));
      }
    } on PlatformException {
      // 不影响其他菜单项，操作时会重新读取规则。
    } on MissingPluginException {
      // 当前平台不支持拦截。
    }
  }

  @override
  void didUpdateWidget(SmsThreadActions oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.loadingContact != widget.loadingContact ||
        oldWidget.contactName != widget.contactName) {
      _loadBlockState();
    }
  }

  Future<void> _call() async {
    if (_busy || _number == null) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _busy = true);
    try {
      await _phone.requestPermissions('call');
      if (!mounted) return;
      // 未获得直接拨号权限时，原生端交给系统拨号盘。
      await _phone.dial(widget.address.trim());
    } on PlatformException {
      if (mounted) AppToast.show(context, l10n.contactCallFailed);
    } on MissingPluginException {
      if (mounted) AppToast.show(context, l10n.contactCallFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _setBlocked(bool blocked) async {
    if (_hasContact) return;
    final l10n = AppLocalizations.of(context);
    final number = _number;
    if (number == null) return;
    try {
      final saved = await _blocker.setNumberBlocked(number, blocked: blocked);
      if (!mounted) return;
      setState(() => _blocked = blocked);
      if (blocked && (!saved.enabled || !saved.smsDefault)) {
        AppToast.show(
          context,
          l10n.phoneSmsBlockInactive,
          actionLabel: l10n.settings,
          onAction: _openSmsSettings,
        );
      } else {
        AppToast.show(
          context,
          blocked
              ? l10n.phoneSmsBlocked(number)
              : l10n.phoneSmsUnblocked(number),
        );
      }
    } on PlatformException {
      if (mounted) {
        AppToast.show(
          context,
          blocked ? l10n.phoneSmsBlockFailed : l10n.phoneSmsUnblockFailed,
        );
      }
    } on MissingPluginException {
      if (mounted) AppToast.show(context, l10n.phoneSmsBlockUnsupported);
    }
  }

  Future<void> _openSmsSettings() async {
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const CallBlockerPage(initialSms: true),
      ),
    );
    if (mounted) await _loadBlockState();
  }

  Future<void> _select(_ThreadAction action) async {
    if (_busy || widget.loadingContact) return;
    if (_number == null && action != _ThreadAction.delete) return;
    setState(() => _busy = true);
    try {
      final address = widget.address.trim();
      final bool? saved;
      switch (action) {
        case _ThreadAction.edit:
          saved = await showEditContactForNumber(
            context,
            address,
            contactName: widget.contactName,
          );
        case _ThreadAction.create:
          saved = await showContactEditor(
            context,
            ContactEditPage(initialPhone: address),
          );
        case _ThreadAction.update:
          saved = await showAddToExistingContact(context, address);
        case _ThreadAction.block:
        case _ThreadAction.unblock:
          await _setBlocked(action == _ThreadAction.block);
          return;
        case _ThreadAction.delete:
          widget.onDelete?.call();
          return;
      }
      if (mounted && saved == true) await widget.onContactSaved();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final l10n = AppLocalizations.of(context);
    final hasNumber = _number != null;

    PopupMenuItem<_ThreadAction> item(
      _ThreadAction action,
      IconData icon,
      String label, {
      bool enabled = true,
    }) {
      final deletion = action == _ThreadAction.delete;
      final color = !enabled
          ? p.mutedText
          : deletion
          ? p.danger
          : p.text;
      return PopupMenuItem(
        value: action,
        enabled: enabled,
        child: Row(
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(width: 12),
            Flexible(
              child: Text(label, style: TextStyle(fontSize: 15, color: color)),
            ),
          ],
        ),
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          key: const ValueKey('thread-call'),
          tooltip: l10n.contactCall,
          onPressed: hasNumber && !_busy ? _call : null,
          icon: const Icon(Icons.phone_rounded, size: 22),
        ),
        PopupMenuButton<_ThreadAction>(
          key: const ValueKey('thread-more'),
          enabled: !_busy && !widget.loadingContact,
          tooltip: MaterialLocalizations.of(context).showMenuTooltip,
          icon: const Icon(Icons.more_vert_rounded),
          position: PopupMenuPosition.under,
          color: p.surface,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          elevation: 6,
          onSelected: _select,
          itemBuilder: (_) => [
            if (_hasContact)
              item(
                _ThreadAction.edit,
                Icons.edit_outlined,
                l10n.contactEditTitle,
                enabled: hasNumber,
              )
            else ...[
              item(
                _ThreadAction.create,
                Icons.person_add_alt_1_rounded,
                l10n.contactsAdd,
                enabled: hasNumber,
              ),
              item(
                _ThreadAction.update,
                Icons.person_search_outlined,
                l10n.phoneSmsUpdateContact,
                enabled: hasNumber,
              ),
              const PopupMenuDivider(),
              item(
                _blocked ? _ThreadAction.unblock : _ThreadAction.block,
                _blocked ? Icons.remove_circle_outline : Icons.block_rounded,
                _blocked
                    ? l10n.phoneSmsRemoveFromBlacklist
                    : l10n.phoneSmsAddToBlacklist,
                enabled: hasNumber && CallBlockerService.isSupportedPlatform,
              ),
            ],
            item(
              _ThreadAction.delete,
              Icons.delete_outline_rounded,
              l10n.phoneSmsDelete,
              enabled: widget.onDelete != null,
            ),
          ],
        ),
      ],
    );
  }
}

Future<bool> confirmSmsDeletion(
  BuildContext context, {
  required bool conversation,
  String? address,
}) async {
  final l10n = AppLocalizations.of(context);
  final palette = AppPalette.of(context);
  final target = conversation ? 'conversation' : 'message';
  final question = !conversation
      ? l10n.phoneSmsDeleteMessageConfirm
      : address == null || address.isEmpty
      ? l10n.phoneSmsDeleteConversationConfirm
      : l10n.phoneSmsDeleteThreadWarning(address);
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: palette.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      title: Text(
        conversation
            ? l10n.phoneSmsDeleteConversationTitle
            : l10n.phoneSmsDeleteMessageTitle,
        style: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w700,
          color: palette.text,
        ),
      ),
      content: Text(
        question,
        style: TextStyle(fontSize: 15, color: palette.text),
      ),
      actions: [
        TextButton(
          key: ValueKey('$target-delete-cancel'),
          style: TextButton.styleFrom(foregroundColor: palette.text),
          onPressed: () => Navigator.pop(dialogContext, false),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          key: ValueKey('$target-delete-confirm'),
          onPressed: () => Navigator.pop(dialogContext, true),
          style: FilledButton.styleFrom(
            backgroundColor: palette.solidDanger,
            foregroundColor: Colors.white,
          ),
          child: Text(l10n.phoneSmsDelete),
        ),
      ],
    ),
  );
  return confirmed == true;
}
