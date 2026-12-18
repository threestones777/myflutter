import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:intaroado/l10n/app_localizations.dart';
import 'package:intaroado/services/phone_attribution.dart';
import 'package:intaroado/services/phone_sms_service.dart';
import 'package:intaroado/services/sms_body_parser.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/app_theme.dart';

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
      await _service.sendSms(address: widget.address, body: text);
      if (!mounted) return;
      _input.clear();
      setState(() {
        _messages = [
          ..._messages,
          SmsMessage(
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

  void _showSnack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = AppPalette.of(context);
    return Scaffold(
      backgroundColor: palette.bg,
      appBar: AppBar(
        backgroundColor: palette.bg,
        foregroundColor: palette.text,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        titleSpacing: 8,
        leading: BackButton(color: palette.link),
        title: _buildHeaderTitle(l10n, palette),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: palette.hairline),
        ),
      ),
      body: SafeArea(
        top: false,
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
    );
  }

  Widget _buildHeaderTitle(AppLocalizations l10n, AppPalette palette) {
    final name = _contactName;
    final address = widget.address;
    final title = name ?? (address.isEmpty ? '—' : address);
    final numberStyle = TextStyle(
      fontSize: 11.5,
      height: 1.2,
      color: palette.textSecondary,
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
              color: palette.text,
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
            style: TextStyle(fontSize: 12, color: palette.mutedText),
          ),
        ),
      );
    }
    return ListView.builder(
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
            _MessageBubble(message: message),
          ],
        );
      },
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
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      decoration: BoxDecoration(
        color: palette.bg,
        border: Border(top: BorderSide(color: palette.hairline)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: palette.outline.withValues(alpha: 0.55),
                ),
              ),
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
                  hintStyle: TextStyle(fontSize: 14, color: palette.mutedText),
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: _input,
            builder: (context, value, _) {
              final ready = value.text.trim().isNotEmpty && !_sending;
              return Material(
                color: ready ? palette.accent : palette.tint,
                shape: const CircleBorder(),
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
                            Icons.arrow_upward,
                            size: 20,
                            color: ready
                                ? palette.onAccent
                                : palette.textSecondary,
                          ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _MessageBubble extends StatefulWidget {
  const _MessageBubble({required this.message});

  final SmsMessage message;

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
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(l10n.phoneSmsCodeCopied)));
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
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.phoneSmsLinkFailed)));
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
    final bubble = Container(
      constraints: BoxConstraints(maxWidth: availableWidth * 0.78),
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9.5),
      decoration: BoxDecoration(
        color: mine ? palette.main : palette.field,
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(18),
          topRight: const Radius.circular(18),
          bottomLeft: Radius.circular(mine ? 18 : 6),
          bottomRight: Radius.circular(mine ? 6 : 18),
        ),
      ),
      child: Text.rich(TextSpan(children: spans, style: bodyStyle)),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: mine
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        children: [
          bubble,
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
