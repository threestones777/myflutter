import 'package:flutter/services.dart';
import 'package:intaroado/l10n/app_localizations.dart';
import 'package:intaroado/services/call_blocker_service.dart'
    show normalizePhoneNumber;
import 'package:intaroado/services/phone_sms_service.dart';
import 'package:material_ui/material_ui.dart';

import '../services/app_theme.dart';
import '../widgets/app_toast.dart';
import '../widgets/glass.dart';
import './sms_thread.dart';

class DialPadPage extends StatefulWidget {
  const DialPadPage({super.key, this.initialNumber = ''});

  final String initialNumber;

  @override
  State<DialPadPage> createState() => _DialPadPageState();
}

class _DialPadPageState extends State<DialPadPage> {
  static const _service = PhoneSmsService();
  static const _keys = [
    ['1', '2', '3'],
    ['4', '5', '6'],
    ['7', '8', '9'],
    ['*', '0', '#'],
  ];

  late String _number = widget.initialNumber;
  bool _busy = false;

  void _append(String digit) {
    setState(() => _number += digit);
  }

  void _backspace() {
    if (_number.isEmpty) return;
    setState(() => _number = _number.substring(0, _number.length - 1));
  }

  void _showSnack(String message) {
    if (!mounted) return;
    AppToast.show(context, message);
  }

  Future<void> _call() async {
    if (_number.isEmpty || _busy) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _busy = true);
    try {
      try {
        await _service.requestPermissions('call');
      } on PlatformException {
        // Dialing still works through the system dialer fallback.
      }
      await _service.dial(_number);
    } on PlatformException {
      if (mounted) _showSnack(l10n.phoneSmsLoadFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _message() {
    final l10n = AppLocalizations.of(context);
    final normalized = normalizePhoneNumber(_number);
    if (normalized == null) {
      _showSnack(l10n.phoneSmsNumberInvalid);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SmsThreadPage(address: normalized),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = AppPalette.of(context);
    final onMain = palette.backdropIconBrightness;
    final onBackdrop = palette.onBackdrop;
    final muted = onBackdrop.withValues(alpha: 0.7);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarIconBrightness: onMain,
        statusBarBrightness: onMain == Brightness.dark
            ? Brightness.light
            : Brightness.dark,
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          GlassBackdrop(palette: palette),
          Scaffold(
            backgroundColor: Colors.transparent,
            appBar: AppBar(
              backgroundColor: Colors.transparent,
              elevation: 0,
              foregroundColor: onBackdrop,
              title: Text(l10n.phoneSmsDialPad),
            ),
            body: SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(28, 8, 28, 20),
                    child: Column(
                      children: [
                        Expanded(
                          child: Align(
                            alignment: const Alignment(0, 0.35),
                            child: Text(
                              _number.isEmpty ? '' : _number,
                              key: const ValueKey('dialpad-number'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 32,
                                fontWeight: FontWeight.w600,
                                color: onBackdrop,
                                letterSpacing: 1.2,
                              ),
                            ),
                          ),
                        ),
                        for (final row in _keys)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Row(
                              children: [
                                for (final key in row)
                                  Expanded(
                                    child: _DialKey(
                                      label: key,
                                      onTap: () => _append(key),
                                      foreground: onBackdrop,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: _PadAction(
                                key: const ValueKey('dialpad-message'),
                                icon: Icons.sms_outlined,
                                label: l10n.phoneSmsSendSms,
                                color: muted,
                                onTap: _message,
                              ),
                            ),
                            _CallButton(busy: _busy, onTap: _call),
                            Expanded(
                              child: _PadAction(
                                key: const ValueKey('dialpad-backspace'),
                                icon: Icons.backspace_outlined,
                                label: l10n.phoneSmsBackspace,
                                color: muted,
                                onTap: _number.isEmpty ? null : _backspace,
                                onLongPress: _number.isEmpty
                                    ? null
                                    : () => setState(() => _number = ''),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DialKey extends StatelessWidget {
  const _DialKey({
    required this.label,
    required this.onTap,
    required this.foreground,
  });

  final String label;
  final VoidCallback onTap;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              foreground.withValues(alpha: 0.2),
              foreground.withValues(alpha: 0.07),
            ],
          ),
          border: Border.all(color: foreground.withValues(alpha: 0.2)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            key: ValueKey('dialpad-key-$label'),
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: 66,
              height: 66,
              child: Center(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w500,
                    color: foreground,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CallButton extends StatelessWidget {
  const _CallButton({required this.busy, required this.onTap});

  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color.lerp(palette.main, Colors.white, 0.2)!, palette.main],
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: palette.isDark ? 0.28 : 0.5),
        ),
        boxShadow: [
          BoxShadow(
            color: palette.glassShadow,
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: const ValueKey('dialpad-call'),
          customBorder: const CircleBorder(),
          onTap: busy ? null : onTap,
          child: SizedBox(
            width: 72,
            height: 72,
            child: busy
                ? Padding(
                    padding: const EdgeInsets.all(22),
                    child: CircularProgressIndicator(
                      strokeWidth: 2.4,
                      color: palette.onMain,
                    ),
                  )
                : Icon(Icons.call, size: 30, color: palette.onMain),
          ),
        ),
      ),
    );
  }
}

class _PadAction extends StatelessWidget {
  const _PadAction({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    this.onTap,
    this.onLongPress,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      onLongPress: onLongPress,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 22,
              color: enabled ? color : color.withValues(alpha: 0.35),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                color: enabled ? color : color.withValues(alpha: 0.35),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
