import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:intaroado/l10n/app_localizations.dart';
import 'package:intaroado/services/phone_attribution.dart';
import 'package:intaroado/services/phone_sms_service.dart';
import 'package:intaroado/services/sms_body_parser.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/app_theme.dart';
import '../widgets/app_toast.dart';
import '../widgets/glass.dart';

class SmsThreadPage extends StatefulWidget {
  const SmsThreadPage({
    super.key,
    this.threadId,
    required this.address,
    this.contactName,
  });

  final int? threadId;
  final String address;
  final String? contactName;

  @override
  State<SmsThreadPage> createState() => _SmsThreadPageState();
}

class _SmsThreadPageState extends State<SmsThreadPage> {
  static const _service = PhoneSmsService();

  final TextEditingController _input = TextEditingController();
  final ScrollController _scroll = ScrollController();
  List<SmsMessage> _messages = [];
  String? _contactName;
  PhoneAttribution? _attribution;
  bool _loading = false;
  bool _sending = false;
  int? _selectedIndex;

  @override
  void initState() {
    super.initState();
    _contactName = widget.contactName;
    unawaited(_loadContactName());
    unawaited(_loadAttribution());
    final threadId = widget.threadId;
    if (threadId != null) {
      _loading = true;
      _loadThread(threadId);
    }
  }

  Future<void> _loadContactName() async {
    if (widget.address.isEmpty) return;
    try {
      final names = await _service.getContactNames([widget.address]);
      final name = names[widget.address];
      if (!mounted || name == null || name == _contactName) return;
      setState(() => _contactName = name);
    } on PlatformException {
      // Keep showing the number.
    } on MissingPluginException {
      // Keep showing the number.
    }
  }

  Future<void> _loadAttribution() async {
    if (widget.address.isEmpty) return;
    try {
      final attributions = await _service.getAttributions([widget.address]);
      final attribution = attributions[widget.address];
      if (!mounted || attribution == null) return;
      setState(() => _attribution = attribution);
    } on PlatformException {
      // Attribution is optional; keep the header as is.
    } on MissingPluginException {
      // Attribution is optional; keep the header as is.
    }
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _loadThread(int threadId) async {
    try {
      final messages = await _service.getThread(threadId);
      try {
        await _service.markThreadRead(threadId);
      } on PlatformException {
        // The unread flag stays until the next successful update.
      }
      if (!mounted) return;
      setState(() {
        _messages = messages;
        _selectedIndex = null;
        _loading = false;
      });
      _scrollToBottom();
    } on PlatformException {
      if (mounted) setState(() => _loading = false);
    } on MissingPluginException {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      }
    });
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _sending) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _sending = true);
    try {
      final id = await _service.sendSms(address: widget.address, body: text);
      if (!mounted) return;
      _input.clear();
      setState(() {
        _selectedIndex = null;
        _messages = [
          ..._messages,
          SmsMessage(
            id: id ?? -1,
            address: widget.address,
            body: text,
            date: DateTime.now().millisecondsSinceEpoch,
            type: SmsMessage.typeSent,
          ),
        ];
      });
      _scrollToBottom();
    } on PlatformException {
      if (mounted) _showSnack(l10n.phoneSmsSendFailed);
    } on MissingPluginException {
      if (mounted) _showSnack(l10n.phoneSmsSendFailed);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _copyMessage(int index) {
    if (index < 0 || index >= _messages.length) return;
    final l10n = AppLocalizations.of(context);
    Clipboard.setData(ClipboardData(text: _messages[index].body));
    setState(() => _selectedIndex = null);
    _showSnack(l10n.phoneSmsMessageCopied);
  }

  Future<void> _deleteMessage(int index) async {
    if (index < 0 || index >= _messages.length) return;
    final l10n = AppLocalizations.of(context);
    final palette = AppPalette.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: palette.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(
          l10n.phoneSmsDeleteMessageTitle,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: palette.text,
          ),
        ),
        content: Text(
          l10n.phoneSmsDeleteMessageConfirm,
          style: TextStyle(fontSize: 15, color: palette.text),
        ),
        actions: [
          TextButton(
            key: const ValueKey('message-delete-cancel'),
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            key: const ValueKey('message-delete-confirm'),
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
    if (!mounted) return;
    if (confirmed != true) {
      setState(() => _selectedIndex = null);
      return;
    }
    if (index >= _messages.length) return;
    final message = _messages[index];
    if (message.id < 0) {
      _showSnack(l10n.phoneSmsDeleteFailed);
      return;
    }
    try {
      await _service.deleteMessage(message.id);
      if (!mounted) return;
      setState(() {
        _messages.removeAt(index);
        _selectedIndex = null;
      });
    } on PlatformException {
      if (mounted) _showSnack(l10n.phoneSmsDeleteFailed);
    } on MissingPluginException {
      if (mounted) _showSnack(l10n.phoneSmsDeleteFailed);
    }
  }

  void _showSnack(String message) {
    AppToast.show(context, message);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = AppPalette.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: palette.onBackdrop,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        titleSpacing: 8,
        leading: BackButton(color: palette.onBackdrop),
        flexibleSpace: ClipRect(
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [palette.glassHighlight, palette.glassFill],
                ),
              ),
            ),
          ),
        ),
        title: _buildHeaderTitle(l10n, palette),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: palette.glassBorder),
        ),
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          GlassBackdrop(palette: palette),
          SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.only(
                top: MediaQuery.paddingOf(context).top + kToolbarHeight + 1,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: Column(
                    children: [
                      Expanded(child: _buildMessages(l10n)),
                      _buildComposer(l10n),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderTitle(AppLocalizations l10n, AppPalette palette) {
    final name = _contactName;
    final address = widget.address;
    final title = name ?? (address.isEmpty ? '—' : address);
    final numberStyle = TextStyle(
      fontSize: 11.5,
      height: 1.2,
      color: palette.onBackdrop.withValues(alpha: 0.76),
    );
    final attribution = _attribution;
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Flexible(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 15,
              height: 1.2,
              fontWeight: FontWeight.w600,
              color: palette.onBackdrop,
            ),
          ),
        ),
        if (name != null && address.isNotEmpty) ...[
          const SizedBox(width: 6),
          Text(address, maxLines: 1, style: numberStyle),
        ],
        if (attribution != null && attribution.label.isNotEmpty) ...[
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              attribution.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: numberStyle,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildMessages(AppLocalizations l10n) {
    final palette = AppPalette.of(context);
    if (_loading) {
      return Center(child: CircularProgressIndicator(color: palette.accent));
    }
    if (_messages.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Text(
            l10n.phoneSmsEmptyThread,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              color: palette.onBackdrop.withValues(alpha: 0.84),
            ),
          ),
        ),
      );
    }
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: _selectedIndex == null
          ? null
          : () => setState(() => _selectedIndex = null),
      child: ListView.builder(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
        itemCount: _messages.length,
        itemBuilder: (context, index) {
          final message = _messages[index];
          final showDay =
              index == 0 || !_sameDay(_messages[index - 1].date, message.date);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (showDay)
                Padding(
                  padding: const EdgeInsets.only(top: 6, bottom: 10),
                  child: Text(
                    _dayLabel(l10n, message.date),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11.5, color: palette.mutedText),
                  ),
                ),
              _MessageBubble(
                message: message,
                selected: _selectedIndex == index,
                onLongPress: () => setState(() {
                  _selectedIndex = _selectedIndex == index ? null : index;
                }),
                onCopy: () => _copyMessage(index),
                onDelete: () => _deleteMessage(index),
              ),
            ],
          );
        },
      ),
    );
  }

  bool _sameDay(int firstMs, int secondMs) {
    final first = DateTime.fromMillisecondsSinceEpoch(firstMs);
    final second = DateTime.fromMillisecondsSinceEpoch(secondMs);
    return first.year == second.year &&
        first.month == second.month &&
        first.day == second.day;
  }

  String _dayLabel(AppLocalizations l10n, int milliseconds) {
    final time = DateTime.fromMillisecondsSinceEpoch(milliseconds);
    final now = DateTime.now();
    final day = DateTime(time.year, time.month, time.day);
    final today = DateTime(now.year, now.month, now.day);
    final diff = today.difference(day).inDays;
    if (diff == 0) return l10n.phoneSmsToday;
    if (diff == 1) return l10n.phoneSmsYesterday;
    return formatPhoneSmsTime(day.millisecondsSinceEpoch);
  }

  Widget _buildComposer(AppLocalizations l10n) {
    final palette = AppPalette.of(context);
    return ClipRect(
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                palette.glassHighlight.withValues(
                  alpha: palette.isDark ? 0.82 : 0.86,
                ),
                palette.glassFill,
              ],
            ),
            border: Border(top: BorderSide(color: palette.glassBorder)),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: GlassSurface(
                    borderRadius: 22,
                    blur: 0,
                    shadow: false,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: TextField(
                      key: const ValueKey('thread-input'),
                      controller: _input,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      style: TextStyle(fontSize: 14.5, color: palette.text),
                      decoration: InputDecoration(
                        hintText: l10n.phoneSmsMessageHint,
                        hintStyle: TextStyle(
                          fontSize: 14,
                          color: palette.mutedText,
                        ),
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 12,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _input,
                  builder: (context, value, _) {
                    final ready = value.text.trim().isNotEmpty && !_sending;
                    return Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: ready
                            ? LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  Color.lerp(
                                    palette.accent,
                                    Colors.white,
                                    0.28,
                                  )!,
                                  palette.accent,
                                ],
                              )
                            : null,
                        color: ready ? null : palette.tint,
                        border: Border.all(
                          color: ready
                              ? Colors.white.withValues(
                                  alpha: palette.isDark ? 0.28 : 0.5,
                                )
                              : palette.glassBorder,
                        ),
                        boxShadow: ready
                            ? [
                                BoxShadow(
                                  color: palette.glassShadow,
                                  blurRadius: 12,
                                  offset: const Offset(0, 4),
                                ),
                              ]
                            : null,
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Material(
                        type: MaterialType.transparency,
                        child: InkWell(
                          key: const ValueKey('thread-send'),
                          customBorder: const CircleBorder(),
                          onTap: _sending ? null : _send,
                          child: SizedBox(
                            width: 40,
                            height: 40,
                            child: _sending
                                ? Padding(
                                    padding: const EdgeInsets.all(11),
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.2,
                                      color: palette.textSecondary,
                                    ),
                                  )
                                : Icon(
                                    Icons.send_outlined,
                                    size: 20,
                                    color: ready
                                        ? palette.onAccent
                                        : palette.textSecondary,
                                  ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MessageBubble extends StatefulWidget {
  const _MessageBubble({
    required this.message,
    required this.selected,
    required this.onLongPress,
    required this.onCopy,
    required this.onDelete,
  });

  final SmsMessage message;
  final bool selected;
  final VoidCallback onLongPress;
  final VoidCallback onCopy;
  final VoidCallback onDelete;

  @override
  State<_MessageBubble> createState() => _MessageBubbleState();
}

class _MessageBubbleState extends State<_MessageBubble> {
  final List<TapGestureRecognizer> _recognizers = [];

  @override
  void dispose() {
    _clearRecognizers();
    super.dispose();
  }

  void _clearRecognizers() {
    for (final recognizer in _recognizers) {
      recognizer.dispose();
    }
    _recognizers.clear();
  }

  void _copyCode(String code) {
    final l10n = AppLocalizations.of(context);
    Clipboard.setData(ClipboardData(text: code));
    AppToast.show(context, l10n.phoneSmsCodeCopied);
  }

  Future<void> _openLink(String url) async {
    final l10n = AppLocalizations.of(context);
    var opened = false;
    try {
      opened = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      opened = false;
    }
    if (!opened && mounted) {
      AppToast.show(context, l10n.phoneSmsLinkFailed);
    }
  }

  TapGestureRecognizer _tap(void Function() onTap) {
    final recognizer = TapGestureRecognizer()..onTap = onTap;
    _recognizers.add(recognizer);
    return recognizer;
  }

  @override
  Widget build(BuildContext context) {
    _clearRecognizers();
    final l10n = AppLocalizations.of(context);
    final palette = AppPalette.of(context);
    final message = widget.message;
    final mine = message.type == SmsMessage.typeSent;
    final bodyStyle = TextStyle(
      fontSize: 14.5,
      height: 1.4,
      color: mine ? palette.onMain : palette.text,
    );
    final linkColor = mine ? palette.onMain : palette.accent;
    final linkStyle = bodyStyle.copyWith(
      color: linkColor,
      decoration: TextDecoration.underline,
      decorationColor: linkColor,
    );
    final codeStyle = bodyStyle.copyWith(
      fontWeight: FontWeight.w700,
      color: linkColor,
      decoration: TextDecoration.underline,
      decorationColor: linkColor,
      decorationStyle: TextDecorationStyle.dotted,
    );
    final spans = <InlineSpan>[];
    for (final segment in parseSmsBody(message.body)) {
      switch (segment.kind) {
        case SmsBodySegmentKind.text:
          spans.add(TextSpan(text: segment.text, style: bodyStyle));
        case SmsBodySegmentKind.link:
          spans.add(
            TextSpan(
              text: segment.text,
              style: linkStyle,
              recognizer: _tap(() => _openLink(segment.text)),
            ),
          );
        case SmsBodySegmentKind.code:
          spans.add(
            TextSpan(
              text: segment.text,
              style: codeStyle,
              recognizer: _tap(() => _copyCode(segment.text)),
            ),
          );
      }
    }
    // 长短信要占满整行，短短信仍按内容收缩；可用宽度与列表内边距对齐。
    final availableWidth =
        MediaQuery.sizeOf(context).width.clamp(0.0, 640.0) - 32;
    final bubble = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onLongPress: widget.onLongPress,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: availableWidth * 0.78),
        child: GlassSurface(
          blur: 0,
          shadow: false,
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9.5),
          radiusOverride: BorderRadius.only(
            topLeft: const Radius.circular(18),
            topRight: const Radius.circular(18),
            bottomLeft: Radius.circular(mine ? 18 : 6),
            bottomRight: Radius.circular(mine ? 6 : 18),
          ),
          fillColor: mine
              ? palette.main.withValues(alpha: 0.84)
              : palette.glassFill,
          highlightColor: mine
              ? Color.lerp(
                  palette.main,
                  Colors.white,
                  0.16,
                )!.withValues(alpha: 0.78)
              : palette.glassHighlight,
          borderColor: mine
              ? palette.onMain.withValues(alpha: 0.22)
              : palette.glassBorder,
          child: Text.rich(TextSpan(children: spans, style: bodyStyle)),
        ),
      ),
    );
    final actions = AnimatedSize(
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: !widget.selected
          ? const SizedBox.shrink()
          : Padding(
              padding: EdgeInsets.only(left: mine ? 0 : 8, right: mine ? 8 : 0),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _BubbleActionButton(
                    key: const ValueKey('message-action-copy'),
                    icon: Icons.copy_outlined,
                    tooltip: l10n.phoneSmsCopyMessage,
                    background: palette.tint,
                    foreground: palette.accent,
                    border: palette.accent.withValues(alpha: 0.28),
                    onTap: widget.onCopy,
                  ),
                  const SizedBox(width: 6),
                  _BubbleActionButton(
                    key: const ValueKey('message-action-delete'),
                    icon: Icons.delete_outline,
                    tooltip: l10n.phoneSmsDelete,
                    background: palette.dangerTint,
                    foreground: palette.danger,
                    border: palette.danger.withValues(alpha: 0.3),
                    onTap: widget.onDelete,
                    delay: const Duration(milliseconds: 55),
                  ),
                ],
              ),
            ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: mine
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: mine
                ? MainAxisAlignment.end
                : MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (mine) actions,
              Flexible(child: bubble),
              if (!mine) actions,
            ],
          ),
          const SizedBox(height: 3),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              _clock(message.date),
              style: TextStyle(
                fontSize: 10,
                height: 1.2,
                color: palette.mutedText,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _clock(int milliseconds) {
    final time = DateTime.fromMillisecondsSinceEpoch(milliseconds);
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }
}

class _BubbleActionButton extends StatefulWidget {
  const _BubbleActionButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.background,
    required this.foreground,
    required this.border,
    required this.onTap,
    this.delay = Duration.zero,
  });

  final IconData icon;
  final String tooltip;
  final Color background;
  final Color foreground;
  final Color border;
  final VoidCallback onTap;
  final Duration delay;

  @override
  State<_BubbleActionButton> createState() => _BubbleActionButtonState();
}

class _BubbleActionButtonState extends State<_BubbleActionButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );
  late final Animation<double> _scale = CurvedAnimation(
    parent: _controller,
    curve: Curves.elasticOut,
  );
  Timer? _delayTimer;

  @override
  void initState() {
    super.initState();
    if (widget.delay == Duration.zero) {
      _controller.forward();
    } else {
      _delayTimer = Timer(widget.delay, () {
        if (mounted) _controller.forward();
      });
    }
  }

  @override
  void dispose() {
    _delayTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: _scale,
      child: Tooltip(
        message: widget.tooltip,
        child: Material(
          color: widget.background,
          shape: CircleBorder(side: BorderSide(color: widget.border)),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: widget.onTap,
            child: SizedBox(
              width: 36,
              height: 36,
              child: Icon(widget.icon, size: 18, color: widget.foreground),
            ),
          ),
        ),
      ),
    );
  }
}
