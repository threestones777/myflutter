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
import '../widgets/app_toast.dart';
import '../widgets/glass.dart';
import '../widgets/sms_verification_card.dart';
import 'sms_thread_actions.dart';

class SmsThreadPage extends StatefulWidget {
  const SmsThreadPage({
    super.key,
    this.threadId,
    required this.address,
    this.contactName,
    this.autofocus = false,
  });

  final int? threadId;
  final String address;
  final String? contactName;
  final bool autofocus;

  @override
  State<SmsThreadPage> createState() => _SmsThreadPageState();
}

class _SmsThreadPageState extends State<SmsThreadPage> {
  static const _service = PhoneSmsService();

  final TextEditingController _input = TextEditingController();
  final ScrollController _scroll = ScrollController();
  Key _toolbarKey = UniqueKey();
  List<SmsMessage> _messages = [];
  String? _contactName;
  bool _loadingContact = false;
  PhoneAttribution? _attribution;
  bool _loading = false;
  bool _sending = false;
  bool _deletingThread = false;
  final _originals = <SmsMessage>{};
  int? _selectedIndex;

  @override
  void reassemble() {
    super.reassemble();
    // 热重载时单独重建顶栏，避免旧的操作区残留并阻断点击，保留正文和输入框。
    _toolbarKey = UniqueKey();
  }

  @override
  void initState() {
    super.initState();
    _contactName = widget.contactName;
    if (widget.address.isNotEmpty) {
      _loadingContact = true;
      unawaited(_loadContactName());
    }
    unawaited(_loadAttribution());
    final threadId = widget.threadId;
    if (threadId != null) {
      _loading = true;
      _loadThread(threadId);
    }
  }

  Future<void> _loadContactName({bool afterSave = false}) async {
    String? name = _contactName;
    try {
      final names = await _service.getContactNames([widget.address]);
      // 初次查询可沿用入口传来的姓名。编辑后原号码可能已从联系人移除。
      name = names[widget.address] ?? (afterSave ? null : widget.contactName);
    } on PlatformException {
      // 保留已有标题。
    } on MissingPluginException {
      // 当前平台没有通讯录服务。
    }
    if (!mounted) return;
    setState(() {
      _contactName = name;
      _loadingContact = false;
    });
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
    if (text.isEmpty || _sending || _deletingThread) return;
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

  Future<void> _deleteThread() async {
    if (_deletingThread || _sending || _messages.isEmpty) return;
    final saved = _messages.where((m) => m.id >= 0).lastOrNull;
    if (widget.threadId == null && saved == null) return;
    final confirmed = await confirmSmsDeletion(
      context,
      conversation: true,
      address: widget.address,
    );
    if (!confirmed || !mounted) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _deletingThread = true);
    try {
      // 新建会话没有 threadId，只通过已保存的短信 ID 获取，避免按号码猜测。
      final threadId =
          widget.threadId ?? await _service.getMessageThreadId(saved!.id);
      if (!mounted) return;
      if (threadId == null || threadId < 0) {
        _showSnack(l10n.phoneSmsDeleteFailed);
        return;
      }
      await _service.deleteConversation(threadId);
      if (!mounted) return;
      if (ModalRoute.of(context)?.isCurrent != true) return;
      if (Navigator.canPop(context)) {
        Navigator.of(context).pop();
      } else {
        setState(() {
          _messages.clear();
          _originals.clear();
          _selectedIndex = null;
        });
      }
    } on PlatformException {
      if (mounted) _showSnack(l10n.phoneSmsDeleteFailed);
    } on MissingPluginException {
      if (mounted) _showSnack(l10n.phoneSmsDeleteFailed);
    } finally {
      if (mounted) setState(() => _deletingThread = false);
    }
  }

  Future<void> _deleteMessage(int index) async {
    if (index < 0 || index >= _messages.length) return;
    final l10n = AppLocalizations.of(context);
    final confirmed = await confirmSmsDeletion(context, conversation: false);
    if (!mounted) return;
    if (!confirmed) {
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
        _originals.remove(_messages.removeAt(index));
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

  void _goBack() {
    final route = ModalRoute.of(context);
    if (route == null || !route.isCurrent || route.isFirst) return;
    FocusScope.of(context).unfocus();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = AppPalette.of(context);
    final name = _contactName?.trim() ?? '';
    final number = widget.address;
    final location = _attribution?.label.trim() ?? '';
    final showNumber = name.isNotEmpty && number.isNotEmpty && name != number;
    final hasDetails = showNumber || location.isNotEmpty;
    final textScale = MediaQuery.textScalerOf(context);
    final titleHeight =
        textScale.scale(19) * 1.2 +
        (hasDetails ? textScale.scale(13) * 1.25 + 4 : 0);
    final lightMain =
        ThemeData.estimateBrightnessForColor(palette.main) == Brightness.light;
    final header = palette.isDark
        ? palette.heroEnd
        : Color.lerp(palette.surface, palette.main, lightMain ? 0.72 : 0.3)!;
    final ink = palette.isDark
        ? palette.onMain
        : Color.lerp(palette.main, Colors.black, 0.74)!;

    return Stack(
      fit: StackFit.expand,
      children: [
        GlassBackdrop(palette: palette),
        Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            key: _toolbarKey,
            systemOverlayStyle: AppPalette.overlayFor(header),
            backgroundColor: Colors.transparent,
            foregroundColor: ink,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            scrolledUnderElevation: 0,
            toolbarHeight: (titleHeight + 24).clamp(64.0, double.infinity),
            centerTitle: false,
            titleSpacing: 4,
            actions: [
              SmsThreadActions(
                address: number,
                contactName: name,
                loadingContact: _loadingContact,
                onContactSaved: () => _loadContactName(afterSave: true),
                onDelete:
                    !_sending &&
                        !_deletingThread &&
                        _messages.isNotEmpty &&
                        (widget.threadId != null ||
                            _messages.any((m) => m.id >= 0))
                    ? _deleteThread
                    : null,
              ),
            ],
            leadingWidth: 64,
            // 保持圆形底色大小，整个左侧区域都能点击返回。
            leading: Stack(
              fit: StackFit.expand,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(
                        alpha: palette.isDark ? 0.10 : 0.36,
                      ),
                    ),
                  ),
                ),
                BackButton(
                  key: const ValueKey('thread-back'),
                  onPressed: _goBack,
                  color: ink,
                  style: IconButton.styleFrom(iconSize: 21),
                ),
              ],
            ),
            flexibleSpace: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(24),
                ),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [header, Color.lerp(header, palette.surface, 0.38)!],
                ),
                boxShadow: [
                  BoxShadow(
                    color: palette.glassShadow.withValues(alpha: 0.12),
                    blurRadius: 16,
                    offset: const Offset(0, 5),
                    spreadRadius: -5,
                  ),
                ],
              ),
              child: const SizedBox.expand(),
            ),
            title: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    name.isNotEmpty
                        ? name
                        : number.isEmpty
                        ? '—'
                        : number,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                      height: 1.2,
                      color: ink,
                    ),
                  ),
                ),
                if (hasDetails) ...[
                  const SizedBox(height: 4),
                  DefaultTextStyle(
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      height: 1.25,
                      color: ink.withValues(alpha: 0.82),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (showNumber) Text(number),
                          if (showNumber && location.isNotEmpty)
                            const Text('  ·  '),
                          if (location.isNotEmpty) Text(location),
                        ],
                      ),
                    ),
                  ),
                ],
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
        ),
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
                showOriginal: _originals.contains(message),
                onToggleOriginal: () => setState(() {
                  if (!_originals.remove(message)) _originals.add(message);
                  _selectedIndex = null;
                }),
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
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
      child: GlassSurface(
        key: const ValueKey('thread-composer'),
        borderRadius: 28,
        padding: const EdgeInsets.fromLTRB(18, 4, 4, 4),
        borderColor: palette.main.withValues(
          alpha: palette.isDark ? 0.55 : 0.30,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                key: const ValueKey('thread-input'),
                controller: _input,
                autofocus: widget.autofocus,
                minLines: 1,
                maxLines: 4,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _send(),
                style: TextStyle(
                  fontSize: 15,
                  height: 1.4,
                  color: palette.text,
                ),
                decoration: InputDecoration(
                  hintText: l10n.phoneSmsMessageHint,
                  hintStyle: TextStyle(color: palette.mutedText),
                  border: InputBorder.none,
                  filled: false,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 13),
                ),
              ),
            ),
            const SizedBox(width: 8),
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: _input,
              builder: (context, value, _) {
                final ready =
                    value.text.trim().isNotEmpty &&
                    !_sending &&
                    !_deletingThread;
                return IconButton(
                  key: const ValueKey('thread-send'),
                  tooltip: l10n.phoneSmsSend,
                  onPressed: ready ? _send : null,
                  style: IconButton.styleFrom(
                    fixedSize: const Size.square(42),
                    backgroundColor: palette.main,
                    foregroundColor: palette.onMain,
                    disabledBackgroundColor: palette.main.withValues(
                      alpha: 0.16,
                    ),
                    disabledForegroundColor: palette.textSecondary,
                    shape: const CircleBorder(),
                  ),
                  icon: _sending
                      ? SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: palette.textSecondary,
                          ),
                        )
                      : const Icon(Icons.send_rounded, size: 20),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _MessageBubble extends StatefulWidget {
  const _MessageBubble({
    required this.message,
    required this.showOriginal,
    required this.onToggleOriginal,
    required this.selected,
    required this.onLongPress,
    required this.onCopy,
    required this.onDelete,
  });

  final SmsMessage message;
  final bool showOriginal;
  final VoidCallback onToggleOriginal;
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
    final segments = parseSmsBody(message.body);
    final codes = segments
        .where((part) => part.kind == SmsBodySegmentKind.code)
        .map((part) => part.text)
        .toSet();
    final canShowCard =
        message.type == SmsMessage.typeInbox && codes.length == 1;
    final showCard = canShowCard && !widget.showOriginal;
    final availableWidth =
        MediaQuery.sizeOf(context).width.clamp(0.0, 640.0) - 32;
    final cardWidth = (availableWidth * 0.9).clamp(0.0, 360.0);
    final clock = Text(
      _clock(message.date),
      style: TextStyle(fontSize: 11, height: 1.2, color: palette.mutedText),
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
          if (showCard) ...[
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onLongPress: widget.onLongPress,
              child: SizedBox(
                width: cardWidth,
                child: SmsVerificationCard(
                  code: codes.single,
                  body: message.body,
                  onCopy: () => _copyCode(codes.single),
                ),
              ),
            ),
            if (widget.selected) actions,
          ] else
            Row(
              mainAxisAlignment: mine
                  ? MainAxisAlignment.end
                  : MainAxisAlignment.start,
              children: [
                if (mine) actions,
                Flexible(child: _originalBubble(segments, availableWidth)),
                if (!mine) actions,
              ],
            ),
          if (canShowCard)
            SizedBox(
              width: cardWidth,
              child: Row(
                children: [
                  const SizedBox(width: 4),
                  clock,
                  const SizedBox(width: 8),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: widget.onToggleOriginal,
                        style: TextButton.styleFrom(
                          foregroundColor: palette.link,
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          textStyle: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        child: Text(
                          showCard
                              ? l10n.phoneSmsShowOriginal
                              : l10n.phoneSmsShowCard,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 3, 4, 0),
              child: clock,
            ),
        ],
      ),
    );
  }

  Widget _originalBubble(List<SmsBodySegment> segments, double availableWidth) {
    final palette = AppPalette.of(context);
    final mine = widget.message.type == SmsMessage.typeSent;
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
    for (final segment in segments) {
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
    return GestureDetector(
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
