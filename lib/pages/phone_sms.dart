import 'dart:async';

import 'package:flutter/services.dart';
import 'package:intaroado/l10n/app_localizations.dart';
import 'package:intaroado/services/call_blocker_service.dart' show normalizePhoneNumber;
import 'package:intaroado/services/phone_attribution.dart';
import 'package:intaroado/services/phone_sms_service.dart';
import 'package:material_ui/material_ui.dart';

import './dial_pad.dart';
import './sms_thread.dart';

const _navDeep = Color(0xFF143229);
const _mint = Color(0xFFC4F8E7);
const _accent = Color(0xFF1C6E64);
const _tint = Color(0xFFE7F3EF);
const _background = Color(0xFFF3F6F5);
const _field = Color(0xFFF2F5F4);
const _textPrimary = Color(0xFF1D2925);
const _textSecondary = Color(0xFF5F6C68);
const _muted = Color(0xFF8A9591);
const _danger = Color(0xFFB34A42);
const _hintStyle = TextStyle(fontSize: 12, color: _textSecondary, height: 1.4);

enum _Mode { call, sms }

class PhoneSmsPage extends StatefulWidget {
  const PhoneSmsPage({super.key});

  @override
  State<PhoneSmsPage> createState() => _PhoneSmsPageState();
}

class _PhoneSmsPageState extends State<PhoneSmsPage>
    with WidgetsBindingObserver {
  static const _service = PhoneSmsService();

  bool _loading = true;
  bool _loadError = false;
  bool _refreshing = false;
  bool _busyRole = false;
  PhoneSmsState _state = const PhoneSmsState.initial();
  _Mode _mode = _Mode.call;
  List<CallLogEntry> _calls = [];
  List<SmsConversation> _conversations = [];
  Map<String, PhoneAttribution> _attributions = const {};

  @override
  void initState() {
    super.initState();
    if (PhoneSmsService.isSupportedPlatform) {
      WidgetsBinding.instance.addObserver(this);
      PhoneSmsService.incomingDial.addListener(_onIncomingDial);
      unawaited(_load());
      _onIncomingDial();
    }
  }

  @override
  void dispose() {
    if (PhoneSmsService.isSupportedPlatform) {
      WidgetsBinding.instance.removeObserver(this);
      PhoneSmsService.incomingDial.removeListener(_onIncomingDial);
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refresh());
    }
  }

  void _onIncomingDial() {
    final number = PhoneSmsService.incomingDial.value;
    if (number == null || number.isEmpty || !mounted) return;
    PhoneSmsService.incomingDial.value = null;
    _openDialPad(initial: number);
  }

  Future<void> _load() async {
    try {
      final state = await _service.getState();
      final calls = state.callLogGranted
          ? await _service.getCallLog()
          : <CallLogEntry>[];
      final conversations = state.smsGranted
          ? await _service.getConversations()
          : <SmsConversation>[];
      final attributions = await _fetchAttributions(calls);
      // The splash screen briefly hosts this page under another route and then
      // replaces the whole stack. Only consume the pending number once this
      // page is the current route, so the number survives to the real home.
      if (!mounted) return;
      final route = ModalRoute.of(context);
      final pending = route == null || route.isCurrent
          ? await _service.takePendingDialNumber()
          : null;
      if (!mounted) return;
      setState(() {
        _state = state;
        _calls = calls;
        _conversations = conversations;
        _attributions = attributions;
        _loading = false;
      });
      if (pending != null && pending.isNotEmpty) {
        _openDialPad(initial: pending);
      }
    } on MissingPluginException {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadError = true;
        });
      }
    } on PlatformException {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadError = true;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadError = true;
        });
      }
    }
  }

  void _retry() {
    setState(() {
      _loading = true;
      _loadError = false;
    });
    unawaited(_load());
  }

  Future<void> _refresh() async {
    if (_refreshing || !mounted) return;
    setState(() => _refreshing = true);
    try {
      final state = await _service.getState();
      final calls = state.callLogGranted
          ? await _service.getCallLog()
          : <CallLogEntry>[];
      final conversations = state.smsGranted
          ? await _service.getConversations()
          : <SmsConversation>[];
      final attributions = await _fetchAttributions(calls);
      if (!mounted) return;
      setState(() {
        _state = state;
        _calls = calls;
        _conversations = conversations;
        _attributions = attributions;
      });
    } on PlatformException {
      // Keep the last known data.
    } on MissingPluginException {
      // Keep the last known data.
    } catch (_) {
      // Keep the last known data.
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  Future<Map<String, PhoneAttribution>> _fetchAttributions(
    List<CallLogEntry> calls,
  ) async {
    if (calls.isEmpty) return const {};
    try {
      return await _service.getAttributions(
        calls.map((item) => item.number).toSet().toList(),
      );
    } on PlatformException {
      return const {};
    } on MissingPluginException {
      return const {};
    }
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _grant(String kind) async {
    final l10n = AppLocalizations.of(context);
    try {
      final state = await _service.requestPermissions(kind);
      if (!mounted) return;
      setState(() => _state = state);
      await _refresh();
    } on PlatformException {
      if (mounted) _showSnack(l10n.phoneSmsRefreshFailed);
    } on MissingPluginException {
      if (mounted) _showSnack(l10n.phoneSmsLoadFailed);
    }
  }

  Future<void> _requestRole({required bool phone}) async {
    if (_busyRole) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _busyRole = true);
    try {
      final granted = phone
          ? await _service.requestPhoneRole().timeout(const Duration(minutes: 3))
          : await _service.requestSmsRole().timeout(const Duration(minutes: 3));
      if (!mounted) return;
      if (!granted) _showSnack(l10n.phoneSmsRoleDenied);
      await _refresh();
    } on TimeoutException {
      if (mounted) _showSnack(l10n.phoneSmsRoleDenied);
    } on MissingPluginException {
      if (mounted) _showSnack(l10n.phoneSmsLoadFailed);
    } on PlatformException {
      if (mounted) _showSnack(l10n.phoneSmsRoleDenied);
    } catch (_) {
      if (mounted) _showSnack(l10n.phoneSmsRoleDenied);
    } finally {
      if (mounted) setState(() => _busyRole = false);
    }
  }

  Future<void> _callNumber(String number) async {
    final l10n = AppLocalizations.of(context);
    try {
      if (!_state.callGranted) {
        final state = await _service.requestPermissions('call');
        if (mounted) setState(() => _state = state);
      }
      await _service.dial(number);
    } on PlatformException {
      if (mounted) _showSnack(l10n.phoneSmsLoadFailed);
    } on MissingPluginException {
      if (mounted) _showSnack(l10n.phoneSmsLoadFailed);
    }
  }

  Future<void> _confirmCallBack(String number) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(
          l10n.phoneSmsCallBackConfirm,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        content: Text(
          number,
          style: const TextStyle(
            fontSize: 15,
            color: _textPrimary,
            letterSpacing: 0.3,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(backgroundColor: _accent),
            child: Text(l10n.phoneSmsCallBack),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) await _callNumber(number);
  }

  Future<void> _deleteCall(CallLogEntry entry) async {
    final l10n = AppLocalizations.of(context);
    try {
      if (!_state.callLogWriteGranted) {
        final state = await _service.requestPermissions('callLogWrite');
        if (mounted) setState(() => _state = state);
        if (!state.callLogWriteGranted) {
          if (mounted) _showSnack(l10n.phoneSmsDeleteFailed);
          return;
        }
      }
      await _service.deleteCallLogEntry(entry.id);
      if (mounted) {
        setState(() => _calls.removeWhere((item) => item.id == entry.id));
      }
    } on PlatformException {
      if (mounted) _showSnack(l10n.phoneSmsDeleteFailed);
    } on MissingPluginException {
      if (mounted) _showSnack(l10n.phoneSmsDeleteFailed);
    }
  }

  Future<void> _deleteConversation(SmsConversation conversation) async {
    final l10n = AppLocalizations.of(context);
    try {
      await _service.deleteConversation(conversation.threadId);
      if (mounted) {
        setState(
          () => _conversations.removeWhere(
            (item) => item.threadId == conversation.threadId,
          ),
        );
      }
    } on PlatformException {
      if (mounted) _showSnack(l10n.phoneSmsDeleteFailed);
    } on MissingPluginException {
      if (mounted) _showSnack(l10n.phoneSmsDeleteFailed);
    }
  }

  Future<void> _openDialPad({String initial = ''}) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DialPadPage(initialNumber: initial),
      ),
    );
    if (mounted) unawaited(_refresh());
  }

  Future<void> _openThread(SmsConversation conversation) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SmsThreadPage(
          threadId: conversation.threadId,
          address: conversation.address,
        ),
      ),
    );
    if (mounted) unawaited(_refresh());
  }

  Future<void> _startNewMessage() async {
    final number = await showDialog<String>(
      context: context,
      builder: (_) => const _RecipientDialog(),
    );
    if (number == null || !mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SmsThreadPage(address: number),
      ),
    );
    if (mounted) unawaited(_refresh());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (!PhoneSmsService.isSupportedPlatform) {
      return _CenteredMessage(
        icon: Icons.phone_in_talk_outlined,
        title: l10n.phoneSms,
        message: l10n.phoneSmsAndroidOnly,
      );
    }
    if (_loading) {
      return const ColoredBox(
        color: _background,
        child: Center(child: CircularProgressIndicator(color: _accent)),
      );
    }
    if (_loadError) {
      return _CenteredMessage(
        icon: Icons.cloud_off_outlined,
        title: l10n.phoneSms,
        message: l10n.phoneSmsLoadFailed,
        action: FilledButton(
          onPressed: _retry,
          style: FilledButton.styleFrom(backgroundColor: _accent),
          child: Text(l10n.callBlockerRetry),
        ),
      );
    }
    if (!_state.supported) {
      return _CenteredMessage(
        icon: Icons.phone_in_talk_outlined,
        title: l10n.phoneSms,
        message: l10n.phoneSmsAndroidOnly,
      );
    }
    final view = View.of(context);
    final statusBar = view.padding.top / view.devicePixelRatio;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      sized: false,
      value: const SystemUiOverlayStyle(
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
      child: ColoredBox(
        color: _background,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  top: -statusBar,
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Column(
                    children: [
                      _buildHero(l10n, statusBar),
                      Expanded(
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: _mode == _Mode.call
                                  ? _buildCallTab(l10n)
                                  : _buildSmsTab(l10n),
                            ),
                            Positioned(
                              left: 0,
                              right: 0,
                              bottom: 16,
                              child: Center(child: _buildComposeButton(l10n)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHero(AppLocalizations l10n, double statusBar) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF214B3E), _navDeep],
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      padding: EdgeInsets.fromLTRB(18, statusBar + 8, 18, 14),
      child: _buildModeSwitch(l10n),
    );
  }

  Widget _buildModeSwitch(AppLocalizations l10n) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Expanded(
            child: _ModeOption(
              key: const ValueKey('phone-sms-mode-call'),
              icon: Icons.call_outlined,
              label: l10n.phoneSmsModeCall,
              selected: _mode == _Mode.call,
              onTap: () => setState(() => _mode = _Mode.call),
            ),
          ),
          const SizedBox(width: 3),
          Expanded(
            child: _ModeOption(
              key: const ValueKey('phone-sms-mode-sms'),
              icon: Icons.sms_outlined,
              label: l10n.phoneSmsModeSms,
              selected: _mode == _Mode.sms,
              onTap: () => setState(() => _mode = _Mode.sms),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildComposeButton(AppLocalizations l10n) {
    final callMode = _mode == _Mode.call;
    if (callMode ? !_state.callLogGranted : !_state.smsGranted) {
      return const SizedBox.shrink();
    }
    return Tooltip(
      message: callMode ? l10n.phoneSmsDialPad : l10n.phoneSmsNewSms,
      child: Material(
        key: ValueKey(
          callMode ? 'phone-sms-dialpad-entry' : 'phone-sms-new-message-entry',
        ),
        color: _navDeep,
        elevation: 6,
        shadowColor: Colors.black38,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: callMode ? () => _openDialPad() : _startNewMessage,
          child: SizedBox(
            width: 58,
            height: 58,
            child: Icon(
              callMode ? Icons.dialpad : Icons.add_comment_outlined,
              size: 26,
              color: _mint,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCallTab(AppLocalizations l10n) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 104),
      children: [
        if (!_state.phoneDefault) ...[
          _RoleNotice(
            icon: Icons.phone_in_talk_outlined,
            title: l10n.phoneSmsRoleMissing,
            body: l10n.phoneSmsRoleBody,
            actionLabel: l10n.phoneSmsRoleAction,
            busy: _busyRole,
            onPressed: () => _requestRole(phone: true),
          ),
          const SizedBox(height: 12),
        ],
        if (!_state.callLogGranted)
          _PermissionCard(
            icon: Icons.call_outlined,
            title: l10n.phoneSmsPermCallLogTitle,
            body: l10n.phoneSmsPermCallLogBody,
            actionLabel: l10n.phoneSmsPermAction,
            onPressed: () => _grant('callLog'),
          )
        else ...[
          _SectionCard(
            icon: Icons.history,
            title: l10n.phoneSmsCallLog,
            subtitle: _calls.isEmpty ? null : l10n.phoneSmsCallLogHint,
            badge: _calls.isEmpty ? null : _calls.length,
            child: _calls.isEmpty
                ? Text(l10n.phoneSmsNoCalls, style: _hintStyle)
                : Column(
                    children: [
                      for (final entry in _calls)
                        _SwipeToDelete(
                          key: ValueKey('call-swipe-${entry.id}'),
                          deleteKey: ValueKey('call-delete-${entry.id}'),
                          onDelete: () => _deleteCall(entry),
                          child: _CallLogRow(
                            entry: entry,
                            attribution: _attributions[entry.number],
                            onTap: () => _callNumber(entry.number),
                            onLongPress: () => _confirmCallBack(entry.number),
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ],
    );
  }

  Widget _buildSmsTab(AppLocalizations l10n) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 104),
      children: [
        if (!_state.smsDefault) ...[
          _RoleNotice(
            icon: Icons.sms_failed_outlined,
            title: l10n.callBlockerSmsRoleMissing,
            body: l10n.phoneSmsSmsRoleBody,
            actionLabel: l10n.phoneSmsSmsRoleAction,
            busy: _busyRole,
            onPressed: () => _requestRole(phone: false),
          ),
          const SizedBox(height: 12),
        ],
        if (!_state.smsGranted)
          _PermissionCard(
            icon: Icons.sms_outlined,
            title: l10n.phoneSmsPermSmsTitle,
            body: l10n.phoneSmsPermSmsBody,
            actionLabel: l10n.phoneSmsPermAction,
            onPressed: () => _grant('sms'),
          )
        else ...[
          _SectionCard(
            icon: Icons.forum_outlined,
            title: l10n.phoneSmsConversations,
            subtitle: _conversations.isEmpty
                ? null
                : l10n.phoneSmsConversationsHint,
            badge: _conversations.isEmpty ? null : _conversations.length,
            child: _conversations.isEmpty
                ? Text(l10n.phoneSmsNoConversations, style: _hintStyle)
                : Column(
                    children: [
                      for (final conversation in _conversations)
                        _SwipeToDelete(
                          key: ValueKey(
                            'conversation-swipe-${conversation.threadId}',
                          ),
                          deleteKey: ValueKey(
                            'conversation-delete-${conversation.threadId}',
                          ),
                          onDelete: () => _deleteConversation(conversation),
                          child: _ConversationRow(
                            conversation: conversation,
                            onTap: () => _openThread(conversation),
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ],
    );
  }
}

class _ModeOption extends StatelessWidget {
  const _ModeOption({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? _navDeep : Colors.white70;
    return Material(
      color: selected ? Colors.white : Colors.transparent,
      borderRadius: BorderRadius.circular(11),
      child: InkWell(
        borderRadius: BorderRadius.circular(11),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoleNotice extends StatelessWidget {
  const _RoleNotice({
    required this.icon,
    required this.title,
    required this.body,
    required this.actionLabel,
    required this.busy,
    required this.onPressed,
  });

  final IconData icon;
  final String title;
  final String body;
  final String actionLabel;
  final bool busy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return _Surface(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: _tint,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, size: 18, color: _accent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: _textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(body, style: _hintStyle),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              onPressed: busy ? null : onPressed,
              style: FilledButton.styleFrom(
                backgroundColor: _accent,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: busy
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Text(actionLabel, style: const TextStyle(fontSize: 12)),
            ),
          ),
        ],
      ),
    );
  }
}

class _PermissionCard extends StatelessWidget {
  const _PermissionCard({
    required this.icon,
    required this.title,
    required this.body,
    required this.actionLabel,
    required this.onPressed,
  });

  final IconData icon;
  final String title;
  final String body;
  final String actionLabel;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return _Surface(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: _tint,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 20, color: _accent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: _textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(body, style: _hintStyle),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              onPressed: onPressed,
              style: FilledButton.styleFrom(
                backgroundColor: _accent,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(actionLabel, style: const TextStyle(fontSize: 12)),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.icon,
    required this.title,
    this.subtitle,
    this.badge,
    required this.child,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final int? badge;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return _Surface(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: _tint,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, size: 18, color: _accent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            title,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: _textPrimary,
                            ),
                          ),
                        ),
                        if (badge != null && badge! > 0) ...[
                          const SizedBox(width: 8),
                          _CountBadge(count: badge!),
                        ],
                      ],
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(subtitle!, style: _hintStyle),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _SwipeToDelete extends StatefulWidget {
  const _SwipeToDelete({
    super.key,
    required this.child,
    required this.onDelete,
    required this.deleteKey,
  });

  final Widget child;
  final VoidCallback onDelete;
  final Key deleteKey;

  @override
  State<_SwipeToDelete> createState() => _SwipeToDeleteState();
}

class _SwipeToDeleteState extends State<_SwipeToDelete> {
  static const double _actionWidth = 60;

  double _offset = 0;
  bool _dragging = false;

  void _handleDragStart(DragStartDetails details) {
    setState(() => _dragging = true);
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    setState(() {
      _offset = (_offset + details.delta.dx).clamp(-_actionWidth, 0.0);
    });
  }

  void _handleDragEnd(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    final open =
        velocity < -150 ||
        (velocity <= 150 && _offset < -_actionWidth / 2);
    setState(() {
      _dragging = false;
      _offset = open ? -_actionWidth : 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final open = _offset < 0;
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Stack(
        children: [
          Positioned(
            top: 0,
            bottom: 0,
            right: 0,
            width: _actionWidth,
            child: Material(
              color: _danger,
              child: InkWell(
                key: widget.deleteKey,
                onTap: widget.onDelete,
                child: Tooltip(
                  message: l10n.phoneSmsDelete,
                  child: const Center(
                    child: Icon(
                      Icons.delete_outline,
                      size: 22,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
          ),
          AnimatedContainer(
            duration: _dragging
                ? Duration.zero
                : const Duration(milliseconds: 160),
            curve: Curves.easeOut,
            transform: Matrix4.translationValues(_offset, 0, 0),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragStart: _handleDragStart,
              onHorizontalDragUpdate: _handleDragUpdate,
              onHorizontalDragEnd: _handleDragEnd,
              onTap: open ? () => setState(() => _offset = 0) : null,
              child: IgnorePointer(
                ignoring: open || _dragging,
                child: ColoredBox(color: Colors.white, child: widget.child),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CallLogRow extends StatelessWidget {
  const _CallLogRow({
    required this.entry,
    required this.attribution,
    required this.onTap,
    required this.onLongPress,
  });

  final CallLogEntry entry;
  final PhoneAttribution? attribution;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final (icon, color, label) = switch (entry.type) {
      CallLogEntry.typeOutgoing => (
        Icons.call_made,
        _accent,
        l10n.phoneSmsOutgoing,
      ),
      CallLogEntry.typeMissed => (Icons.call_missed, _danger, l10n.phoneSmsMissed),
      CallLogEntry.typeRejected => (
        Icons.call_end,
        _danger,
        l10n.phoneSmsMissed,
      ),
      CallLogEntry.typeBlocked => (Icons.block, _danger, l10n.phoneSmsMissed),
      _ => (Icons.call_received, _accent, l10n.phoneSmsIncoming),
    };
    final parts = <String>[label];
    if (attribution != null) parts.add(attribution!.label);
    parts.add(formatPhoneSmsTime(entry.date));
    if (entry.duration > 0) parts.add(_formatDuration(entry.duration));
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onLongPress: onLongPress,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: _field,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 16, color: color),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entry.number,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: _textPrimary,
                      letterSpacing: 0.3,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    parts.join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11.5, color: _muted),
                  ),
                ],
              ),
            ),
            InkResponse(
              key: ValueKey('call-callback-${entry.id}'),
              radius: 20,
              customBorder: const CircleBorder(),
              onTap: onTap,
              onLongPress: onLongPress,
              child: const Padding(
                padding: EdgeInsets.all(6),
                child: Icon(Icons.call, size: 17, color: _accent),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatDuration(int seconds) {
    if (seconds >= 3600) {
      final h = seconds ~/ 3600;
      final m = (seconds % 3600) ~/ 60;
      final s = seconds % 60;
      return '$h:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
    }
    return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
  }
}

class _ConversationRow extends StatelessWidget {
  const _ConversationRow({required this.conversation, required this.onTap});

  final SmsConversation conversation;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final unread = conversation.unread > 0;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: _field,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.sms_outlined, size: 16, color: _accent),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          conversation.address.isEmpty
                              ? '—'
                              : conversation.address,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: _textPrimary,
                            letterSpacing: 0.3,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        formatPhoneSmsTime(conversation.date),
                        style: const TextStyle(fontSize: 11, color: _muted),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          conversation.snippet,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.35,
                            color: unread ? _textPrimary : _textSecondary,
                          ),
                        ),
                      ),
                      if (unread) ...[
                        const SizedBox(width: 8),
                        Container(
                          constraints: const BoxConstraints(minWidth: 18),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: _danger,
                            borderRadius: BorderRadius.circular(30),
                          ),
                          child: Text(
                            '${conversation.unread}',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecipientDialog extends StatefulWidget {
  const _RecipientDialog();

  @override
  State<_RecipientDialog> createState() => _RecipientDialogState();
}

class _RecipientDialogState extends State<_RecipientDialog> {
  final TextEditingController _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final l10n = AppLocalizations.of(context);
    final normalized = normalizePhoneNumber(_controller.text);
    if (normalized == null) {
      setState(() => _error = l10n.phoneSmsNumberInvalid);
      return;
    }
    Navigator.pop(context, normalized);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final radius = BorderRadius.circular(14);
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      title: Text(
        l10n.phoneSmsNewSms,
        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
      ),
      content: TextField(
        controller: _controller,
        autofocus: true,
        keyboardType: TextInputType.phone,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _submit(),
        onChanged: (_) {
          if (_error != null) setState(() => _error = null);
        },
        decoration: InputDecoration(
          hintText: l10n.phoneSmsRecipient,
          hintStyle: const TextStyle(fontSize: 13.5, color: _muted),
          errorText: _error,
          filled: true,
          fillColor: _field,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 14,
          ),
          border: OutlineInputBorder(
            borderRadius: radius,
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: radius,
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: radius,
            borderSide: const BorderSide(color: _accent, width: 1.5),
          ),
          errorBorder: OutlineInputBorder(
            borderRadius: radius,
            borderSide: const BorderSide(color: _danger, width: 1.2),
          ),
          focusedErrorBorder: OutlineInputBorder(
            borderRadius: radius,
            borderSide: const BorderSide(color: _danger, width: 1.5),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: _submit,
          style: FilledButton.styleFrom(backgroundColor: _accent),
          child: Text(l10n.confirm),
        ),
      ],
    );
  }
}

class _Surface extends StatelessWidget {
  const _Surface({
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE3E9E7)),
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

class _CountBadge extends StatelessWidget {
  const _CountBadge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 22),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: _tint,
        borderRadius: BorderRadius.circular(30),
      ),
      child: Text(
        '$count',
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: _accent,
        ),
      ),
    );
  }
}

class _CenteredMessage extends StatelessWidget {
  const _CenteredMessage({
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: _background,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: _tint,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Icon(icon, size: 30, color: _accent),
              ),
              const SizedBox(height: 16),
              Text(
                title,
                style: Theme.of(context).textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.w700),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(message, textAlign: TextAlign.center, style: _hintStyle),
              if (action != null) ...[const SizedBox(height: 16), action!],
            ],
          ),
        ),
      ),
    );
  }
}
