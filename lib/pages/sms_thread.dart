import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:intaroado/l10n/app_localizations.dart';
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
  bool _loading = false;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _contactName = widget.contactName;
    unawaited(_loadContactName());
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
        backgroundColor: palette.main,
        foregroundColor: palette.onMain,
        title: _contactName == null
            ? Text(
                widget.address,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _contactName!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    widget.address,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: palette.onMain.withValues(alpha: 0.72),
                    ),
                  ),
                ],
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
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      itemCount: _messages.length,
      itemBuilder: (context, index) {
        final message = _messages[index];
        return _MessageBubble(message: message);
      },
    );
  }

  Widget _buildComposer(AppLocalizations l10n) {
    final palette = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(
          top: BorderSide(color: palette.outline.withValues(alpha: 0.6)),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: palette.field,
                borderRadius: BorderRadius.circular(20),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: TextField(
                key: const ValueKey('thread-input'),
                controller: _input,
                minLines: 1,
                maxLines: 4,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _send(),
                style: TextStyle(fontSize: 14, color: palette.text),
                decoration: InputDecoration(
                  hintText: l10n.phoneSmsMessageHint,
                  hintStyle: TextStyle(
                    fontSize: 13.5,
                    color: palette.mutedText,
                  ),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 11),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            key: const ValueKey('thread-send'),
            onPressed: _sending ? null : _send,
            tooltip: l10n.phoneSmsSend,
            icon: _sending
                ? SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: palette.accent,
                    ),
                  )
                : Icon(Icons.send, color: palette.accent),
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
      fontSize: 14,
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
        MediaQuery.sizeOf(context).width.clamp(0.0, 640.0) - 28;
    final bubble = Container(
      constraints: BoxConstraints(maxWidth: availableWidth),
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
      decoration: BoxDecoration(
        color: mine ? palette.main : palette.surface,
        border: mine
            ? null
            : Border.all(color: palette.outline.withValues(alpha: 0.55)),
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(16),
          topRight: const Radius.circular(16),
          bottomLeft: Radius.circular(mine ? 16 : 4),
          bottomRight: Radius.circular(mine ? 4 : 16),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text.rich(TextSpan(children: spans, style: bodyStyle)),
          const SizedBox(height: 6),
          Text(
            formatPhoneSmsFullTime(message.date),
            style: TextStyle(
              fontSize: 10,
              color: mine
                  ? palette.onMain.withValues(alpha: 0.7)
                  : palette.mutedText,
            ),
          ),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Column(
        crossAxisAlignment: mine
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        children: [bubble],
      ),
    );
  }
}
