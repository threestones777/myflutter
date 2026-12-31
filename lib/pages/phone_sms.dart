import 'dart:async';

import 'package:flutter/services.dart';
import 'package:intaroado/l10n/app_localizations.dart';
import 'package:intaroado/services/call_blocker_service.dart';
import 'package:intaroado/services/contacts_service.dart';
import 'package:intaroado/services/phone_attribution.dart';
import 'package:intaroado/services/phone_sms_service.dart';
import 'package:material_ui/material_ui.dart';

import '../services/app_theme.dart';
import '../widgets/app_toast.dart';
import '../widgets/glass.dart';
import './call_blocker.dart';
import './contacts.dart';
import './dial_pad.dart';
import './network_control.dart';
import './sms_thread.dart';
import './sms_thread_actions.dart';

enum _Mode { call, sms }

class PhoneSmsPage extends StatefulWidget {
  const PhoneSmsPage({super.key});

  @override
  State<PhoneSmsPage> createState() => _PhoneSmsPageState();
}

class _PhoneSmsPageState extends State<PhoneSmsPage>
    with WidgetsBindingObserver {
  static const int _callPageSize = 50;
  static const _service = PhoneSmsService();
  static const _contactsService = ContactsService();
  static const _callBlockerService = CallBlockerService();

  bool _loading = true;
  bool _loadError = false;
  bool _refreshing = false;
  bool _busyRole = false;
  bool _hasMoreCalls = false;
  bool _loadingMoreCalls = false;
  bool _missedOnly = false;
  int _callRevision = 0;
  int _openRevision = 0;
  bool _selecting = false;
  bool _deletingSelected = false;
  int? _expandedCallId;
  int? _expandedThreadId;
  int _callTotal = 0;
  PhoneSmsState _state = const PhoneSmsState.initial();
  _Mode _mode = _Mode.call;
  final ValueNotifier<bool> _showFloatingDelete = ValueNotifier<bool>(false);
  final ValueNotifier<bool> _showBackToTop = ValueNotifier<bool>(false);
  final GlobalKey _callCardDeleteKey = GlobalKey();
  final GlobalKey _smsCardDeleteKey = GlobalKey();
  final GlobalKey _listViewportKey = GlobalKey();
  final ScrollController _callScroll = ScrollController();
  final ScrollController _smsScroll = ScrollController();
  final PageController _pageController = PageController();
  List<CallLogEntry> _calls = [];
  List<SmsConversation> _conversations = [];
  final Set<int> _selectedCallIds = <int>{};
  final Set<int> _selectedThreadIds = <int>{};
  Set<String> _blockedNumbers = <String>{};
  Map<String, PhoneAttribution> _attributions = const {};
  Map<String, String> _contactNames = const {};

  bool get _selectingCalls => _mode == _Mode.call;

  Set<int> get _currentSelection =>
      _selectingCalls ? _selectedCallIds : _selectedThreadIds;

  List<int> get _currentIds => _selectingCalls
      ? _calls.map((entry) => entry.id).toList()
      : _conversations.map((entry) => entry.threadId).toList();

  bool get _hasSelectableItems =>
      _selectingCalls ? _calls.isNotEmpty : _conversations.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _callScroll.addListener(_onCallScroll);
    if (PhoneSmsService.isSupportedPlatform) {
      WidgetsBinding.instance.addObserver(this);
      PhoneSmsService.incomingDial.addListener(_onIncomingDial);
      PhoneSmsService.incomingOpen.addListener(_onIncomingOpen);
      ContactsService.incomingOpen.addListener(_onIncomingContact);
      unawaited(_load());
      _onIncomingDial();
      if (PhoneSmsService.incomingOpen.value != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _onIncomingOpen());
      }
      if (ContactsService.incomingOpen.value != null) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => _onIncomingContact(),
        );
      }
    }
  }

  @override
  void dispose() {
    _callScroll.removeListener(_onCallScroll);
    _callScroll.dispose();
    _smsScroll.dispose();
    _pageController.dispose();
    if (PhoneSmsService.isSupportedPlatform) {
      WidgetsBinding.instance.removeObserver(this);
      PhoneSmsService.incomingDial.removeListener(_onIncomingDial);
      PhoneSmsService.incomingOpen.removeListener(_onIncomingOpen);
      ContactsService.incomingOpen.removeListener(_onIncomingContact);
    }
    _showFloatingDelete.dispose();
    _showBackToTop.dispose();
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

  void _onIncomingOpen() {
    final target = PhoneSmsService.incomingOpen.value;
    if (target == null || !mounted) return;
    PhoneSmsService.incomingOpen.value = null;
    unawaited(_openTarget(target));
  }

  void _onIncomingContact() {
    final target = ContactsService.incomingOpen.value;
    if (target == null || !mounted) return;
    ContactsService.incomingOpen.value = null;
    unawaited(_openContactTarget(target));
  }

  Future<ContactOpenTarget?> _takePendingContact() async {
    try {
      return await _contactsService.takePendingOpen();
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  Future<void> _openContactTarget(ContactOpenTarget target) async {
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) {
      Navigator.of(context).popUntil((item) => item.isFirst);
    }
    if (!mounted) return;
    if (target.kind == ContactOpenTarget.kindEdit) {
      final id = target.id;
      if (id != null && id > 0) {
        await showContactEditor(context, ContactEditPage(contactId: id));
        if (mounted) unawaited(_refresh());
        return;
      }
    } else if (target.kind == ContactOpenTarget.kindInsert) {
      await showContactEditor(
        context,
        ContactEditPage(initialName: target.name, initialPhone: target.phone),
      );
      if (mounted) unawaited(_refresh());
      return;
    }
    Widget page = const ContactsPage();
    if (target.kind == ContactOpenTarget.kindContact) {
      final id = target.id;
      if (id != null && id > 0) page = ContactsPage(initialExpandedId: id);
    }
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => page));
    if (mounted) unawaited(_refresh());
  }

  Future<void> _openTarget(PhoneSmsOpenTarget target) async {
    final revision = ++_openRevision;
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) {
      // A pushed page (thread, dial pad, settings…) is on top; return to the
      // home page before showing the notification target.
      Navigator.of(context).popUntil((item) => item.isFirst);
    }
    if (!mounted) return;
    if (target.kind == PhoneSmsOpenTarget.kindCalls) {
      _switchMode(_Mode.call);
      if (!_loading) unawaited(_refresh());
      return;
    }
    if (target.kind != PhoneSmsOpenTarget.kindSms) return;
    _switchMode(_Mode.sms);
    if (!_loading) unawaited(_refresh());
    final address = target.address?.trim() ?? '';
    if (address.isEmpty) return;
    final threadId = target.threadId;
    if (threadId != null && threadId >= 0) {
      await _showThread(threadId: threadId, address: address);
      return;
    }
    var conversations = _conversations;
    if (_loading) {
      try {
        conversations = await _service.getConversations();
      } on PlatformException {
        // Fall back to the cached list.
      } on MissingPluginException {
        // Fall back to the cached list.
      }
    }
    // 号码查找期间可能又收到新的打开请求，旧结果不能重复打开会话。
    if (!mounted || revision != _openRevision) return;
    for (final conversation in conversations) {
      if (conversation.address == address) {
        await _openThread(conversation);
        return;
      }
    }
    await _showThread(address: address);
  }

  Future<void> _load() async {
    final revision = ++_callRevision;
    try {
      final state = await _service.getState();
      final callPage = state.callLogGranted
          ? await _service.getCallLog(
              limit: _callPageSize,
              missedOnly: _missedOnly,
            )
          : const CallLogPage(entries: [], hasMore: false, total: 0);
      final calls = callPage.entries;
      final conversations = state.smsGranted
          ? await _service.getConversations()
          : <SmsConversation>[];
      final attributions = await _fetchAttributions(calls);
      if (!mounted) return;
      setState(() {
        _state = state;
        _calls = calls;
        _callTotal = callPage.total;
        _hasMoreCalls = callPage.hasMore;
        _loadingMoreCalls = false;
        _conversations = conversations;
        _attributions = attributions;
        if (!state.contactsGranted) _contactNames = const {};
        _loading = false;
      });
      unawaited(_loadBlockedNumbers());
      if (state.contactsGranted) {
        final contactNames = await _fetchContactNames(calls, conversations);
        if (!mounted) return;
        if (revision == _callRevision) {
          setState(() => _contactNames = contactNames);
        }
      }
      // The splash screen briefly hosts this page under another route and then
      // replaces the whole stack. Only consume pending targets once this
      // page is the current route, so they survive to the real home.
      final route = ModalRoute.of(context);
      final current = route == null || route.isCurrent;
      final pendingDial = current
          ? await _service.takePendingDialNumber()
          : null;
      final pendingOpen = current ? await _service.takePendingOpen() : null;
      final pendingContact = current ? await _takePendingContact() : null;
      if (!mounted) return;
      if (pendingDial != null && pendingDial.isNotEmpty) {
        _openDialPad(initial: pendingDial);
      } else if (pendingOpen != null) {
        unawaited(_openTarget(pendingOpen));
      } else if (pendingContact != null) {
        unawaited(_openContactTarget(pendingContact));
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

  Future<void> _refresh({bool? missedOnly}) async {
    final filter = missedOnly ?? _missedOnly;
    final switching = filter != _missedOnly;
    if (!mounted || _loading || (_refreshing && !switching)) return;
    // 切换分类或刷新后，旧分类的分页结果不能再追加到当前列表。
    final revision = ++_callRevision;
    setState(() {
      _refreshing = true;
      _loadingMoreCalls = false;
    });
    try {
      final state = switching ? _state : await _service.getState();
      final callLimit = !switching && _calls.length > _callPageSize
          ? _calls.length
          : _callPageSize;
      final callPage = state.callLogGranted
          ? await _service.getCallLog(limit: callLimit, missedOnly: filter)
          : const CallLogPage(entries: [], hasMore: false, total: 0);
      final calls = callPage.entries;
      var conversations = _conversations;
      if (!switching) {
        conversations = state.smsGranted
            ? await _service.getConversations()
            : <SmsConversation>[];
      }
      final attributions = await _fetchAttributions(calls);
      if (!mounted || revision != _callRevision || (switching && _selecting)) {
        return;
      }
      setState(() {
        if (switching) {
          _missedOnly = filter;
          _expandedCallId = null;
          _selectedCallIds.clear();
        }
        _state = state;
        _calls = calls;
        _callTotal = callPage.total;
        _hasMoreCalls = callPage.hasMore;
        _loadingMoreCalls = false;
        _conversations = conversations;
        _attributions = attributions;
        if (!state.contactsGranted) _contactNames = const {};
      });
      if (!switching) unawaited(_loadBlockedNumbers());
      if (state.contactsGranted) {
        final contactNames = await _fetchContactNames(calls, conversations);
        if (!mounted || revision != _callRevision) return;
        setState(() => _contactNames = contactNames);
      }
    } catch (_) {
      if (mounted && switching && revision == _callRevision) {
        _showSnack(AppLocalizations.of(context).phoneSmsRefreshFailed);
      }
    } finally {
      if (mounted && revision == _callRevision) {
        setState(() => _refreshing = false);
      }
    }
  }

  void _onCallScroll() {
    if (!_callScroll.hasClients) return;
    final position = _callScroll.position;
    if (position.pixels >= position.maxScrollExtent - 400) {
      unawaited(_loadMoreCalls());
    }
  }

  Future<void> _loadMoreCalls() async {
    if (_loading ||
        _refreshing ||
        _loadingMoreCalls ||
        !_hasMoreCalls ||
        !mounted) {
      return;
    }
    setState(() => _loadingMoreCalls = true);
    final revision = _callRevision;
    try {
      final page = await _service.getCallLog(
        offset: _calls.length,
        limit: _callPageSize,
        missedOnly: _missedOnly,
      );
      if (!mounted || revision != _callRevision) return;
      final existingIds = _calls.map((item) => item.id).toSet();
      final fresh = page.entries
          .where((entry) => !existingIds.contains(entry.id))
          .toList();
      final attributions = await _fetchAttributions(fresh);
      final contactNames = _state.contactsGranted
          ? await _fetchContactNames(fresh, const <SmsConversation>[])
          : const <String, String>{};
      if (!mounted || revision != _callRevision) return;
      setState(() {
        if (fresh.isNotEmpty) {
          _calls = [..._calls, ...fresh];
          _attributions = {..._attributions, ...attributions};
          _contactNames = {..._contactNames, ...contactNames};
        }
        _callTotal = page.total;
        _hasMoreCalls = page.hasMore && fresh.isNotEmpty;
      });
    } on PlatformException {
      // Keep the loaded page; retry on the next scroll.
    } on MissingPluginException {
      // Keep the loaded page; retry on the next scroll.
    } finally {
      if (mounted && revision == _callRevision) {
        setState(() => _loadingMoreCalls = false);
      }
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

  Future<Map<String, String>> _fetchContactNames(
    List<CallLogEntry> calls,
    List<SmsConversation> conversations,
  ) async {
    final numbers = <String>{
      for (final call in calls) call.number,
      for (final conversation in conversations)
        if (conversation.address.isNotEmpty) conversation.address,
    }.toList();
    if (numbers.isEmpty) return const {};
    try {
      return await _service.getContactNames(numbers);
    } on PlatformException {
      return const {};
    } on MissingPluginException {
      return const {};
    }
  }

  void _showSnack(String message) {
    if (!mounted) return;
    AppToast.show(context, message);
  }

  bool _onListScroll(ScrollNotification notification) {
    if (_selecting) return false;
    if (notification.metrics.axis != Axis.vertical) return false;
    final showTop = notification.metrics.pixels > 240;
    if (showTop != _showBackToTop.value) {
      _showBackToTop.value = showTop;
    }
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _updateFloatingDelete(),
    );
    return false;
  }

  void _scrollToTop() {
    final controller = _mode == _Mode.call ? _callScroll : _smsScroll;
    if (!controller.hasClients) return;
    controller.animateTo(
      0,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOut,
    );
  }

  Widget _buildBackToTopButton(AppLocalizations l10n) {
    final palette = AppPalette.of(context);
    return Tooltip(
      message: l10n.phoneSmsBackToTop,
      child: Material(
        key: const ValueKey('phone-sms-back-to-top'),
        color: palette.tint,
        elevation: 6,
        shadowColor: Colors.black38,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: _scrollToTop,
          child: SizedBox(
            width: 48,
            height: 48,
            child: Icon(
              Icons.keyboard_arrow_up,
              size: 24,
              color: palette.accent,
            ),
          ),
        ),
      ),
    );
  }

  void _updateFloatingDelete() {
    if (!mounted) return;
    final cardContext =
        (_mode == _Mode.call ? _callCardDeleteKey : _smsCardDeleteKey)
            .currentContext;

    // The card header button is lazily disposed once scrolled out of view.
    if (cardContext == null) {
      final shouldShow = !_loading && _hasSelectableItems;
      if (shouldShow != _showFloatingDelete.value) {
        _showFloatingDelete.value = shouldShow;
      }
      return;
    }
    final viewportContext = _listViewportKey.currentContext;
    if (viewportContext == null) return;
    final cardBox = cardContext.findRenderObject() as RenderBox?;
    final viewportBox = viewportContext.findRenderObject() as RenderBox?;
    if (cardBox == null || viewportBox == null || !cardBox.hasSize) {
      return;
    }
    final cardBottom = cardBox.localToGlobal(
      Offset(0, cardBox.size.height),
      ancestor: viewportBox,
    );
    final shouldShow = cardBottom.dy <= 0;
    if (shouldShow != _showFloatingDelete.value) {
      _showFloatingDelete.value = shouldShow;
    }
  }

  Widget _buildFloatingDeleteButton(AppLocalizations l10n) {
    final palette = AppPalette.of(context);
    return Tooltip(
      message: l10n.phoneSmsBatchDelete,
      child: Material(
        key: const ValueKey('phone-sms-floating-delete'),
        color: palette.tint,
        elevation: 6,
        shadowColor: Colors.black38,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: _enterSelection,
          child: SizedBox(
            width: 48,
            height: 48,
            child: Icon(Icons.delete_outline, size: 21, color: palette.accent),
          ),
        ),
      ),
    );
  }

  void _switchMode(_Mode mode) {
    if (_mode == mode) return;
    setState(() {
      _mode = mode;
      _selecting = false;
      _selectedCallIds.clear();
      _selectedThreadIds.clear();
      _expandedCallId = null;
      _expandedThreadId = null;
    });
    _showFloatingDelete.value = false;
    _showBackToTop.value = false;
    if (_pageController.hasClients) {
      _pageController.animateToPage(
        mode == _Mode.call ? 0 : 1,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _onPageChanged(int index) {
    final mode = index == 0 ? _Mode.call : _Mode.sms;
    if (_mode == mode) return;
    setState(() {
      _mode = mode;
      _expandedCallId = null;
      _expandedThreadId = null;
    });
    _showFloatingDelete.value = false;
    _showBackToTop.value = false;
  }

  void _enterSelection() {
    setState(() {
      _selectedCallIds.clear();
      _selectedThreadIds.clear();
      _expandedCallId = null;
      _expandedThreadId = null;
      _selecting = true;
    });
  }

  void _cancelSelection() {
    setState(() {
      _selecting = false;
      _selectedCallIds.clear();
      _selectedThreadIds.clear();
    });
  }

  void _toggleSelected(int id) {
    setState(() {
      final selected = _currentSelection;
      if (!selected.remove(id)) selected.add(id);
    });
  }

  void _toggleSelectAll() {
    setState(() {
      final selected = _currentSelection;
      final ids = _currentIds;
      final allSelected = ids.isNotEmpty && ids.every(selected.contains);
      if (allSelected) {
        selected.clear();
      } else {
        selected.addAll(ids);
      }
    });
  }

  Future<void> _deleteSelected() async {
    final l10n = AppLocalizations.of(context);
    final palette = AppPalette.of(context);
    final count = _currentSelection.length;
    if (count == 0 || _deletingSelected) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: palette.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(
          l10n.phoneSmsBatchDelete,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: palette.text,
          ),
        ),
        content: Text(
          l10n.phoneSmsDeleteSelectedConfirm(count),
          style: TextStyle(fontSize: 15, color: palette.text),
        ),
        actions: [
          TextButton(
            key: const ValueKey('batch-delete-cancel'),
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            key: const ValueKey('batch-delete-confirm'),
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
    if (confirmed != true || !mounted) return;

    final callMode = _selectingCalls;
    if (callMode && !_state.callLogWriteGranted) {
      try {
        final state = await _service.requestPermissions('callLogWrite');
        if (mounted) setState(() => _state = state);
        if (!state.callLogWriteGranted) {
          if (mounted) _showSnack(l10n.phoneSmsDeleteFailed);
          return;
        }
      } on PlatformException {
        if (mounted) _showSnack(l10n.phoneSmsDeleteFailed);
        return;
      } on MissingPluginException {
        if (mounted) _showSnack(l10n.phoneSmsDeleteFailed);
        return;
      }
    }

    final ids = _currentSelection.toList();
    setState(() => _deletingSelected = true);
    var deleted = 0;
    try {
      for (final id in ids) {
        if (callMode) {
          await _service.deleteCallLogEntry(id);
        } else {
          await _service.deleteConversation(id);
        }
        deleted++;
      }
    } on PlatformException {
      // Keep the successfully deleted records.
    } on MissingPluginException {
      // Keep the successfully deleted records.
    } finally {
      if (mounted) setState(() => _deletingSelected = false);
    }
    if (!mounted) return;
    setState(() {
      final deletedIds = ids.take(deleted).toSet();
      if (callMode) {
        _calls.removeWhere((entry) => deletedIds.contains(entry.id));
        if (_callTotal > 0 && deleted > 0) {
          _callTotal = (_callTotal - deleted).clamp(0, _callTotal);
        }
      } else {
        _conversations.removeWhere(
          (entry) => deletedIds.contains(entry.threadId),
        );
      }
      _selectedCallIds.clear();
      _selectedThreadIds.clear();
      _selecting = false;
    });
    if (callMode && deleted > 0 && _calls.length < _callPageSize) {
      unawaited(_loadMoreCalls());
    }
    if (deleted > 0) {
      _showSnack(l10n.phoneSmsDeletedSelected(deleted));
    } else {
      _showSnack(l10n.phoneSmsDeleteFailed);
    }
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
          ? await _service.requestPhoneRole().timeout(
              const Duration(minutes: 3),
            )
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
        if (!mounted) return;
        setState(() => _state = state);
      }
      await _service.dial(number);
    } on PlatformException {
      _showSnack(l10n.contactCallFailed);
    } on MissingPluginException {
      _showSnack(l10n.contactCallFailed);
    }
  }

  Future<void> _copyNumber(String number) async {
    final l10n = AppLocalizations.of(context);
    await Clipboard.setData(ClipboardData(text: number));
    _showSnack(l10n.phoneSmsNumberCopied);
  }

  void _toggleCallExpanded(int id) {
    setState(() => _expandedCallId = _expandedCallId == id ? null : id);
  }

  void _toggleThreadExpanded(int id) {
    setState(() => _expandedThreadId = _expandedThreadId == id ? null : id);
  }

  Future<void> _saveContactForNumber(String number) async {
    final saved = await showContactEditor(
      context,
      ContactEditPage(initialPhone: number),
    );
    if (saved == true && mounted) {
      setState(() {
        _expandedCallId = null;
        _expandedThreadId = null;
      });
      unawaited(_refresh());
    }
  }

  Future<void> _editContactForNumber(String rawNumber) async {
    final saved = await showEditContactForNumber(
      context,
      rawNumber,
      contactName: _contactNames[rawNumber],
    );
    if (saved && mounted) unawaited(_refresh());
  }

  Future<void> _deleteCall(CallLogEntry entry) async {
    final l10n = AppLocalizations.of(context);
    final palette = AppPalette.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: palette.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(
          l10n.phoneSmsDeleteCallTitle,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: palette.text,
          ),
        ),
        content: Text(
          l10n.phoneSmsDeleteCallConfirm,
          style: TextStyle(fontSize: 15, color: palette.text),
        ),
        actions: [
          TextButton(
            key: const ValueKey('call-delete-cancel'),
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            key: const ValueKey('call-delete-confirm'),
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
    if (confirmed != true || !mounted) return;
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
        setState(() {
          _calls.removeWhere((item) => item.id == entry.id);
          if (_callTotal > 0) _callTotal--;
          if (_expandedCallId == entry.id) _expandedCallId = null;
        });
      }
    } on PlatformException {
      if (mounted) _showSnack(l10n.phoneSmsDeleteFailed);
    } on MissingPluginException {
      if (mounted) _showSnack(l10n.phoneSmsDeleteFailed);
    }
  }

  Future<void> _loadBlockedNumbers() async {
    if (!CallBlockerService.isSupportedPlatform) return;
    try {
      final state = await _callBlockerService.getState();
      if (!mounted) return;
      setState(() => _blockedNumbers = state.exactNumbers);
    } on MissingPluginException {
      // 没有骚扰拦截能力时保持空名单。
    } on PlatformException {
      // 读取拦截规则失败不影响通话记录展示。
    }
  }

  bool _isBlocked(String rawNumber) {
    final number = normalizePhoneNumber(rawNumber);
    return _blockedNumbers.contains(rawNumber) ||
        (number != null && _blockedNumbers.contains(number));
  }

  Future<void> _toggleBlock(String rawNumber) async {
    final l10n = AppLocalizations.of(context);
    if (!CallBlockerService.isSupportedPlatform) {
      _showSnack(l10n.phoneSmsBlockUnsupported);
      return;
    }
    final number = normalizePhoneNumber(rawNumber);
    if (number == null) {
      _showSnack(l10n.phoneSmsBlockFailed);
      return;
    }
    try {
      final blocked = _isBlocked(rawNumber);
      final saved = await _callBlockerService.setNumberBlocked(
        number,
        blocked: !blocked,
      );
      if (!mounted) return;
      setState(() => _blockedNumbers = saved.exactNumbers);
      _showSnack(
        blocked ? l10n.phoneSmsUnblocked(number) : l10n.phoneSmsBlocked(number),
      );
    } on MissingPluginException {
      if (mounted) _showSnack(l10n.phoneSmsBlockFailed);
    } on PlatformException {
      if (mounted) {
        _showSnack(
          _blockedNumbers.contains(number)
              ? l10n.phoneSmsUnblockFailed
              : l10n.phoneSmsBlockFailed,
        );
      }
    }
  }

  Future<void> _deleteConversation(SmsConversation conversation) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await confirmSmsDeletion(context, conversation: true);
    if (!confirmed || !mounted) return;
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

  Future<void> _openContacts() async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const ContactsPage()));
    if (mounted) unawaited(_refresh());
  }

  Future<void> _openCallBlocker() async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const CallBlockerPage()));
    if (mounted) unawaited(_refresh());
  }

  Future<void> _openNetworkControl() async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const NetworkControlPage()));
    if (mounted) unawaited(_refresh());
  }

  Future<void> _messageFromCall(String number) async {
    final address = number.trim().replaceAll(RegExp(r'[() -]'), '');
    final key = _smsAddressKey(address);
    if (key == null) return;
    if (!_state.smsGranted) {
      await _grant('sms');
      if (!mounted || ModalRoute.of(context)?.isCurrent == false) return;
      if (!_state.smsGranted) {
        _showSnack(AppLocalizations.of(context).phoneSmsPermSmsTitle);
        return;
      }
    }

    // Prefer an exact match, then allow equivalent forms such as +86 and 0086.
    final threads = _conversations.where((item) => item.threadId >= 0);
    final match =
        threads.where((item) => item.address == address).firstOrNull ??
        threads
            .where((item) => _smsAddressKey(item.address) == key)
            .firstOrNull;
    await _showThread(
      threadId: match?.threadId,
      address: address,
      contactName: _contactNames[number] ?? _contactNames[match?.address],
      autofocus: true,
    );
  }

  Future<void> _openThread(SmsConversation conversation) {
    return _showThread(
      threadId: conversation.threadId,
      address: conversation.address,
    );
  }

  Future<void> _showThread({
    int? threadId,
    required String address,
    String? contactName,
    bool autofocus = false,
  }) async {
    if (!mounted || ModalRoute.of(context)?.isCurrent == false) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SmsThreadPage(
          threadId: threadId,
          address: address,
          contactName: contactName ?? _contactNames[address],
          autofocus: autofocus,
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
    await _showThread(address: number);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = AppPalette.of(context);
    final navInset = MediaQuery.paddingOf(context).bottom;
    if (!PhoneSmsService.isSupportedPlatform) {
      return _CenteredMessage(
        icon: Icons.phone_in_talk_outlined,
        title: l10n.phoneSms,
        message: l10n.phoneSmsAndroidOnly,
      );
    }
    if (_loadError) {
      return _CenteredMessage(
        icon: Icons.cloud_off_outlined,
        title: l10n.phoneSms,
        message: l10n.phoneSmsLoadFailed,
        action: FilledButton(
          onPressed: _retry,
          style: FilledButton.styleFrom(
            backgroundColor: palette.main,
            foregroundColor: palette.onMain,
          ),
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
    // 列表在玻璃底栏后方滚动，只在末尾为底栏和悬浮按钮留出空间。
    final listPadding = EdgeInsets.fromLTRB(16, 8, 16, navInset + 104);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      sized: false,
      value: AppPalette.overlayFor(palette.main),
      child: ColoredBox(
        color: Colors.transparent,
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
                          key: _listViewportKey,
                          children: [
                            Positioned.fill(
                              child: NotificationListener<ScrollNotification>(
                                onNotification: _onListScroll,
                                child: PageView(
                                  key: const ValueKey('phone-sms-pager'),
                                  controller: _pageController,
                                  onPageChanged: _onPageChanged,
                                  physics: _selecting
                                      ? const NeverScrollableScrollPhysics()
                                      : const PageScrollPhysics(),
                                  children: [
                                    _buildCallTab(l10n, listPadding),
                                    _buildSmsTab(l10n, listPadding),
                                  ],
                                ),
                              ),
                            ),
                            Positioned(
                              left: 0,
                              right: 0,
                              bottom: navInset + 30,
                              child: Center(child: _buildComposeButton(l10n)),
                            ),
                            Positioned(
                              right: 16,
                              bottom: navInset + 100,
                              child: ValueListenableBuilder<bool>(
                                valueListenable: _showFloatingDelete,
                                builder: (context, show, _) {
                                  if (!show ||
                                      _selecting ||
                                      !_hasSelectableItems) {
                                    return const SizedBox.shrink();
                                  }
                                  return _buildFloatingDeleteButton(l10n);
                                },
                              ),
                            ),
                            Positioned(
                              right: 16,
                              bottom: navInset + 36,
                              child: ValueListenableBuilder<bool>(
                                valueListenable: _showBackToTop,
                                builder: (context, show, _) {
                                  if (!show || _selecting) {
                                    return const SizedBox.shrink();
                                  }
                                  return _buildBackToTopButton(l10n);
                                },
                              ),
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
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppPalette.of(context).main, AppPalette.of(context).heroEnd],
        ),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      padding: EdgeInsets.fromLTRB(18, statusBar + 8, 6, 14),
      child: _selecting
          ? _buildSelectionHeader(l10n)
          : _buildNormalHeader(l10n),
    );
  }

  Widget _buildNormalHeader(AppLocalizations l10n) {
    final palette = AppPalette.of(context);
    return Row(
      children: [
        Expanded(child: _buildModeSwitch(l10n)),
        const SizedBox(width: 2),
        PopupMenuButton<String>(
          key: const ValueKey('phone-sms-more'),
          tooltip: MaterialLocalizations.of(context).showMenuTooltip,
          icon: Icon(Icons.more_vert, color: palette.onMain),
          padding: EdgeInsets.zero,
          color: palette.surface,
          elevation: 4,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          onSelected: (value) {
            if (value == 'contacts') unawaited(_openContacts());
            if (value == 'call_blocker') unawaited(_openCallBlocker());
            if (value == 'network_control') unawaited(_openNetworkControl());
          },
          itemBuilder: (context) => [
            PopupMenuItem<String>(
              value: 'contacts',
              child: Text(
                l10n.contacts,
                style: TextStyle(fontSize: 14.5, color: palette.text),
              ),
            ),
            PopupMenuItem<String>(
              value: 'call_blocker',
              child: Text(
                l10n.callBlocker,
                style: TextStyle(fontSize: 14.5, color: palette.text),
              ),
            ),
            PopupMenuItem<String>(
              value: 'network_control',
              child: Text(
                l10n.networkControl,
                style: TextStyle(fontSize: 14.5, color: palette.text),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSelectionHeader(AppLocalizations l10n) {
    final palette = AppPalette.of(context);
    final selectedCount = _currentSelection.length;
    final ids = _currentIds;
    final allSelected = ids.isNotEmpty && ids.every(_currentSelection.contains);
    final canDelete = _selectingCalls
        ? _state.callLogGranted
        : _state.smsGranted;
    return Row(
      children: [
        IconButton(
          key: const ValueKey('phone-sms-selection-exit'),
          tooltip: MaterialLocalizations.of(context).cancelButtonLabel,
          icon: const Icon(Icons.close),
          color: palette.onMain,
          onPressed: _deletingSelected ? null : _cancelSelection,
        ),
        const SizedBox(width: 2),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                l10n.phoneSmsSelectItems,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: palette.onMain,
                ),
              ),
              if (selectedCount > 0)
                Text(
                  l10n.phoneSmsSelectedCount(selectedCount),
                  style: TextStyle(
                    fontSize: 11.5,
                    color: palette.onMain.withValues(alpha: 0.82),
                  ),
                ),
            ],
          ),
        ),
        IconButton(
          key: const ValueKey('phone-sms-select-all'),
          tooltip: allSelected
              ? l10n.phoneSmsDeselectAll
              : l10n.phoneSmsSelectAll,
          icon: Icon(
            allSelected ? Icons.check_circle : Icons.radio_button_unchecked,
          ),
          color: palette.onMain,
          onPressed: _toggleSelectAll,
        ),
        IconButton(
          key: const ValueKey('phone-sms-delete-selected'),
          tooltip: l10n.phoneSmsBatchDelete,
          icon: _deletingSelected
              ? SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: palette.onMain,
                  ),
                )
              : const Icon(Icons.delete_outline),
          color: palette.onMain,
          onPressed: canDelete && selectedCount > 0 && !_deletingSelected
              ? _deleteSelected
              : null,
        ),
      ],
    );
  }

  Widget _buildModeSwitch(AppLocalizations l10n) {
    final palette = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: palette.onMain.withValues(alpha: 0.12),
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
              onTap: () => _switchMode(_Mode.call),
            ),
          ),
          const SizedBox(width: 3),
          Expanded(
            child: _ModeOption(
              key: const ValueKey('phone-sms-mode-sms'),
              icon: Icons.sms_outlined,
              label: l10n.phoneSmsModeSms,
              selected: _mode == _Mode.sms,
              onTap: () => _switchMode(_Mode.sms),
            ),
          ),
        ],
      ),
    );
  }

  Widget? _buildCardDeleteButton(AppLocalizations l10n, GlobalKey anchorKey) {
    if (_loading || _selecting || !_hasSelectableItems) return null;
    final palette = AppPalette.of(context);
    return KeyedSubtree(
      key: anchorKey,
      child: InkWell(
        key: const ValueKey('phone-sms-batch-delete'),
        onTap: _enterSelection,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: palette.tint,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(Icons.delete_outline, size: 18, color: palette.accent),
        ),
      ),
    );
  }

  Widget _buildComposeButton(AppLocalizations l10n) {
    final palette = AppPalette.of(context);
    if (_loading || _selecting) return const SizedBox.shrink();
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
        color: palette.main,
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
              color: palette.onMain,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCallTab(AppLocalizations l10n, EdgeInsets listPadding) {
    final palette = AppPalette.of(context);
    if (_loading) return const SizedBox.shrink();
    return ListView(
      controller: _callScroll,
      padding: listPadding,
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
          if (!_state.contactsGranted) ...[
            _PermissionCard(
              icon: Icons.contacts_outlined,
              title: l10n.phoneSmsPermContactsTitle,
              body: l10n.phoneSmsPermContactsBody,
              actionLabel: l10n.phoneSmsPermAction,
              onPressed: () => _grant('contacts'),
            ),
            const SizedBox(height: 12),
          ],
          _buildCallListHeader(l10n),
          if (_calls.isEmpty)
            _Surface(
              child: Text(
                _missedOnly ? l10n.phoneSmsNoMissedCalls : l10n.phoneSmsNoCalls,
                style: palette.hintStyle,
              ),
            )
          else
            for (final group in _callDayGroups) ...[
              _DaySection(
                title: _callDayLabel(group.day, l10n),
                children: [
                  for (final (index, entry) in group.entries.indexed) ...[
                    if (index > 0) const _CallRowDivider(),
                    if (_selecting)
                      _CallLogRow(
                        key: ValueKey('call-select-row-${entry.id}'),
                        entry: entry,
                        contactName: _contactNames[entry.number],
                        attribution: _attributions[entry.number],
                        onToggle: () {},
                        onCallBack: () {},
                        onCopy: () {},
                        onAddContact: () {},
                        onEditContact: () {},
                        onBlock: () {},
                        onDelete: () {},
                        blocked: false,
                        selecting: true,
                        selected: _selectedCallIds.contains(entry.id),
                        onRowTap: () => _toggleSelected(entry.id),
                      )
                    else
                      _CallLogRow(
                        entry: entry,
                        contactName: _contactNames[entry.number],
                        attribution: _attributions[entry.number],
                        expanded: _expandedCallId == entry.id,
                        onToggle: () => _toggleCallExpanded(entry.id),
                        onCallBack: () => _callNumber(entry.number),
                        onCopy: () => _copyNumber(entry.number),
                        onSms: () => _messageFromCall(entry.number),
                        onAddContact: () => _saveContactForNumber(entry.number),
                        onEditContact: () =>
                            _editContactForNumber(entry.number),
                        onBlock: () => _toggleBlock(entry.number),
                        blocked: _isBlocked(entry.number),
                        onDelete: () => _deleteCall(entry),
                      ),
                  ],
                ],
              ),
              const SizedBox(height: 18),
            ],
        ],
      ],
    );
  }

  Widget _buildCallListHeader(AppLocalizations l10n) {
    final total = _callTotal > 0 ? _callTotal : _calls.length;
    return _buildListHeader(
      l10n,
      title: l10n.phoneSmsCallLog,
      total: total,
      deleteKey: _callCardDeleteKey,
      filter: _selecting ? null : _buildCallFilter(l10n),
    );
  }

  Widget _buildCallFilter(AppLocalizations l10n) {
    final palette = AppPalette.of(context);
    final color = _missedOnly ? palette.danger : palette.textSecondary;
    final radius = BorderRadius.circular(10);
    return PopupMenuButton<bool>(
      key: const ValueKey('call-log-filter'),
      tooltip: l10n.phoneSmsCallFilter,
      position: PopupMenuPosition.under,
      offset: const Offset(0, 4),
      borderRadius: radius,
      color: palette.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      onSelected: (missed) => unawaited(_refresh(missedOnly: missed)),
      itemBuilder: (_) => [
        for (final missed in [false, true])
          CheckedPopupMenuItem<bool>(
            key: ValueKey(
              missed ? 'call-log-filter-missed' : 'call-log-filter-all',
            ),
            value: missed,
            checked: missed == _missedOnly,
            child: Text(
              missed ? l10n.phoneSmsMissed : l10n.phoneSmsAllCalls,
              style: TextStyle(fontSize: 14, color: palette.text),
            ),
          ),
      ],
      child: Container(
        constraints: const BoxConstraints(minHeight: 36),
        padding: const EdgeInsets.only(left: 11, right: 6),
        decoration: BoxDecoration(
          color: _missedOnly ? palette.dangerTint : palette.tint,
          borderRadius: radius,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _missedOnly ? l10n.phoneSmsMissed : l10n.phoneSmsAllCalls,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
            const SizedBox(width: 2),
            Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: color),
          ],
        ),
      ),
    );
  }

  Widget _buildListHeader(
    AppLocalizations l10n, {
    required String title,
    required int total,
    required GlobalKey deleteKey,
    Widget? filter,
  }) {
    final palette = AppPalette.of(context);
    final deleteButton = _buildCardDeleteButton(l10n, deleteKey);
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 2, 0, 10),
      child: Row(
        children: [
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.1,
                      color: palette.textSecondary,
                    ),
                  ),
                ),
                if (total > 0) ...[
                  const SizedBox(width: 8),
                  _CountBadge(count: total),
                ],
              ],
            ),
          ),
          ?filter,
          if (filter != null && deleteButton != null) const SizedBox(width: 8),
          ?deleteButton,
        ],
      ),
    );
  }

  List<_CallDay> get _callDayGroups {
    final grouped = <DateTime, List<CallLogEntry>>{};
    for (final entry in _calls) {
      final time = DateTime.fromMillisecondsSinceEpoch(entry.date);
      final day = DateTime(time.year, time.month, time.day);
      (grouped[day] ??= <CallLogEntry>[]).add(entry);
    }
    return [
      for (final group in grouped.entries) _CallDay(group.key, group.value),
    ];
  }

  List<_SmsDay> get _smsDayGroups {
    final grouped = <DateTime, List<SmsConversation>>{};
    for (final conversation in _conversations) {
      final time = DateTime.fromMillisecondsSinceEpoch(conversation.date);
      final day = DateTime(time.year, time.month, time.day);
      (grouped[day] ??= <SmsConversation>[]).add(conversation);
    }
    return [
      for (final group in grouped.entries) _SmsDay(group.key, group.value),
    ];
  }

  String _callDayLabel(DateTime day, AppLocalizations l10n) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final diff = today.difference(day).inDays;
    if (diff == 0) return l10n.phoneSmsToday;
    if (diff == 1) return l10n.phoneSmsYesterday;
    return formatPhoneSmsTime(day.millisecondsSinceEpoch);
  }

  Widget _buildSmsTab(AppLocalizations l10n, EdgeInsets listPadding) {
    final palette = AppPalette.of(context);
    if (_loading) return const SizedBox.shrink();
    return ListView(
      controller: _smsScroll,
      padding: listPadding,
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
          if (!_state.contactsGranted) ...[
            _PermissionCard(
              icon: Icons.contacts_outlined,
              title: l10n.phoneSmsPermContactsTitle,
              body: l10n.phoneSmsPermContactsBody,
              actionLabel: l10n.phoneSmsPermAction,
              onPressed: () => _grant('contacts'),
            ),
            const SizedBox(height: 12),
          ],
          _buildListHeader(
            l10n,
            title: l10n.phoneSmsConversations,
            total: _conversations.length,
            deleteKey: _smsCardDeleteKey,
          ),
          if (_conversations.isEmpty)
            _Surface(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
              child: Text(
                l10n.phoneSmsNoConversations,
                style: palette.hintStyle,
              ),
            )
          else
            for (final group in _smsDayGroups) ...[
              _DaySection(
                title: _callDayLabel(group.day, l10n),
                children: [
                  for (final (index, conversation)
                      in group.conversations.indexed) ...[
                    if (index > 0) const _CallRowDivider(indent: 66),
                    if (_selecting)
                      _ConversationRow(
                        key: ValueKey(
                          'conversation-select-row-${conversation.threadId}',
                        ),
                        conversation: conversation,
                        contactName: _contactNames[conversation.address],
                        onTap: () => _toggleSelected(conversation.threadId),
                        selecting: true,
                        selected: _selectedThreadIds.contains(
                          conversation.threadId,
                        ),
                        onRowTap: () => _toggleSelected(conversation.threadId),
                      )
                    else
                      _ConversationRow(
                        conversation: conversation,
                        contactName: _contactNames[conversation.address],
                        expanded: _expandedThreadId == conversation.threadId,
                        onToggle: () =>
                            _toggleThreadExpanded(conversation.threadId),
                        onCopy: () => _copyNumber(conversation.address.trim()),
                        onCall: () => _callNumber(conversation.address.trim()),
                        onAddContact: () =>
                            _saveContactForNumber(conversation.address),
                        onEditContact: () =>
                            _editContactForNumber(conversation.address),
                        onBlock: () => _toggleBlock(conversation.address),
                        blocked: _isBlocked(conversation.address),
                        onDelete: () => _deleteConversation(conversation),
                        onTap: () => _openThread(conversation),
                      ),
                  ],
                ],
              ),
              const SizedBox(height: 14),
            ],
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
    final palette = AppPalette.of(context);
    final color = selected
        ? palette.main
        : palette.onMain.withValues(alpha: 0.72);
    return Material(
      color: selected ? palette.onMain : Colors.transparent,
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
    final palette = AppPalette.of(context);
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
                  color: palette.tint,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, size: 18, color: palette.accent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: palette.text,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(body, style: palette.hintStyle),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              onPressed: busy ? null : onPressed,
              style: FilledButton.styleFrom(
                backgroundColor: palette.main,
                foregroundColor: palette.onMain,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: busy
                  ? SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: palette.onMain,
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
    final palette = AppPalette.of(context);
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
                  color: palette.tint,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 20, color: palette.accent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: palette.text,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(body, style: palette.hintStyle),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              onPressed: onPressed,
              style: FilledButton.styleFrom(
                backgroundColor: palette.main,
                foregroundColor: palette.onMain,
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

class _SelectCircle extends StatelessWidget {
  const _SelectCircle({super.key, required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.all(6),
      child: Icon(
        selected ? Icons.check_circle : Icons.radio_button_unchecked,
        size: 21,
        color: selected ? palette.main : palette.mutedText,
      ),
    );
  }
}

String? _smsAddressKey(String address) {
  final normalized = normalizeSmsSender(address);
  if (normalized == null) return null;
  final trimmed = address.trimLeft();
  if (trimmed.startsWith('+') && !trimmed.startsWith('+86')) {
    return '+$normalized';
  }
  return normalized;
}

class _CallLogRow extends StatelessWidget {
  const _CallLogRow({
    super.key,
    required this.entry,
    required this.contactName,
    required this.attribution,
    required this.onToggle,
    required this.onCallBack,
    required this.onCopy,
    this.onSms,
    required this.onAddContact,
    required this.onEditContact,
    required this.onBlock,
    required this.onDelete,
    this.blocked = false,
    this.expanded = false,
    this.selecting = false,
    this.selected = false,
    this.onRowTap,
  });

  final CallLogEntry entry;
  final String? contactName;
  final PhoneAttribution? attribution;
  final VoidCallback onToggle;
  final VoidCallback onCallBack;
  final VoidCallback onCopy;
  final VoidCallback? onSms;
  final VoidCallback onAddContact;
  final VoidCallback onEditContact;
  final VoidCallback onBlock;
  final VoidCallback onDelete;
  final bool blocked;
  final bool expanded;
  final bool selecting;
  final bool selected;
  final VoidCallback? onRowTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = AppPalette.of(context);
    final (icon, label) = switch (entry.type) {
      CallLogEntry.typeOutgoing => (Icons.call_made, l10n.phoneSmsOutgoing),
      CallLogEntry.typeMissed => (Icons.call_missed, l10n.phoneSmsMissed),
      CallLogEntry.typeRejected => (Icons.call_end, l10n.phoneSmsMissed),
      CallLogEntry.typeBlocked => (Icons.block, l10n.phoneSmsMissed),
      _ => (Icons.call_received, l10n.phoneSmsIncoming),
    };
    final missed = entry.isMissed;
    final name = contactName ?? entry.number;
    final parts = <String>[label, _formatClock(entry.date)];
    if (attribution != null && attribution!.label.isNotEmpty) {
      parts.add(attribution!.label);
    }
    final metaColor = missed
        ? Color.lerp(palette.danger, palette.mutedText, 0.45)!
        : palette.mutedText;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          borderRadius: BorderRadius.zero,
          onTap: selecting ? onRowTap : onToggle,
          onLongPress: selecting ? null : onToggle,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 11, 8, 11),
            child: Row(
              children: [
                _CallAvatar(
                  label: name,
                  hasContact: contactName != null,
                  icon: icon,
                  missed: missed,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: -0.1,
                                      color: missed
                                          ? palette.danger
                                          : palette.text,
                                    ),
                                  ),
                                ),
                                if (contactName != null) ...[
                                  const SizedBox(width: 6),
                                  Text(
                                    entry.number,
                                    maxLines: 1,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      height: 1.2,
                                      color: palette.mutedText,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          if (!selecting) ...[
                            const SizedBox(width: 6),
                            if (entry.duration > 0) ...[
                              Text(
                                _formatDuration(entry.duration),
                                style: TextStyle(
                                  fontSize: 12,
                                  height: 1.2,
                                  color: palette.mutedText,
                                ),
                              ),
                              const SizedBox(width: 2),
                            ],
                            InkResponse(
                              key: ValueKey('call-callback-${entry.id}'),
                              radius: 22,
                              customBorder: const CircleBorder(),
                              onTap: onCallBack,
                              child: Padding(
                                padding: const EdgeInsets.all(6),
                                child: Icon(
                                  Icons.call,
                                  size: 18,
                                  color: palette.link,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Icon(icon, size: 13, color: metaColor),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              parts.join(' · '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                height: 1.2,
                                color: metaColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                if (selecting)
                  _SelectCircle(
                    key: ValueKey('call-select-${entry.id}'),
                    selected: selected,
                  )
                else
                  Icon(
                    expanded ? Icons.expand_less : Icons.expand_more,
                    size: 20,
                    color: palette.mutedText,
                  ),
              ],
            ),
          ),
        ),
        if (expanded && !selecting) ...[
          Divider(
            height: 1,
            thickness: 1,
            indent: 14,
            endIndent: 14,
            color: palette.hairline,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                _CallActionIcon(
                  key: ValueKey('call-action-copy-${entry.id}'),
                  icon: Icons.copy_outlined,
                  tooltip: l10n.phoneSmsCopyNumber,
                  color: palette.accent,
                  onPressed: onCopy,
                ),
                if (onSms != null && _smsAddressKey(entry.number) != null)
                  _CallActionIcon(
                    key: ValueKey('call-action-sms-${entry.id}'),
                    icon: Icons.sms_outlined,
                    tooltip: l10n.phoneSmsSendSms,
                    color: palette.link,
                    onPressed: onSms!,
                  ),
                contactName == null
                    ? _CallActionIcon(
                        key: ValueKey('call-action-add-${entry.id}'),
                        icon: Icons.person_add_alt_1_outlined,
                        tooltip: l10n.phoneSmsAddContact,
                        color: palette.accent,
                        onPressed: onAddContact,
                      )
                    : _CallActionIcon(
                        key: ValueKey('call-action-edit-${entry.id}'),
                        icon: Icons.edit_outlined,
                        tooltip: l10n.contactEdit,
                        color: palette.accent,
                        onPressed: onEditContact,
                      ),
                if (contactName == null)
                  _CallActionIcon(
                    key: ValueKey('call-action-block-${entry.id}'),
                    icon: blocked ? Icons.remove_circle_outline : Icons.block,
                    tooltip: blocked
                        ? l10n.phoneSmsUnblock
                        : l10n.phoneSmsBlock,
                    color: blocked ? palette.mutedText : palette.accent,
                    onPressed: onBlock,
                  ),
                _CallActionIcon(
                  key: ValueKey('call-action-delete-${entry.id}'),
                  icon: Icons.delete_outline,
                  tooltip: l10n.phoneSmsDelete,
                  color: palette.danger,
                  background: palette.dangerTint,
                  onPressed: onDelete,
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  String _formatClock(int milliseconds) {
    final time = DateTime.fromMillisecondsSinceEpoch(milliseconds);
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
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

class _CallActionIcon extends StatelessWidget {
  const _CallActionIcon({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.color,
    required this.onPressed,
    this.background,
  });

  final IconData icon;
  final String tooltip;
  final Color color;
  final Color? background;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Tooltip(
      message: tooltip,
      child: Material(
        color: background ?? palette.field,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(11),
          side: BorderSide(
            color: background != null
                ? color.withValues(alpha: 0.3)
                : palette.outline.withValues(alpha: 0.35),
          ),
        ),
        child: InkWell(
          customBorder: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(11),
          ),
          onTap: onPressed,
          child: SizedBox(
            width: 42,
            height: 32,
            child: Icon(icon, size: 18, color: color),
          ),
        ),
      ),
    );
  }
}

class _CallDay {
  const _CallDay(this.day, this.entries);

  final DateTime day;
  final List<CallLogEntry> entries;
}

class _SmsDay {
  const _SmsDay(this.day, this.conversations);

  final DateTime day;
  final List<SmsConversation> conversations;
}

class _DaySection extends StatelessWidget {
  const _DaySection({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
          child: Text(
            title,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.1,
              color: palette.textSecondary,
            ),
          ),
        ),
        GlassSurface(
          borderRadius: 20,
          blur: 16,
          child: Column(mainAxisSize: MainAxisSize.min, children: children),
        ),
      ],
    );
  }
}

class _CallRowDivider extends StatelessWidget {
  const _CallRowDivider({this.indent = 72});

  final double indent;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      height: 1,
      margin: EdgeInsets.only(left: indent),
      color: palette.outline.withValues(alpha: 0.45),
    );
  }
}

class _CallAvatar extends StatelessWidget {
  const _CallAvatar({
    required this.label,
    required this.hasContact,
    required this.icon,
    required this.missed,
  });

  final String label;
  final bool hasContact;
  final IconData icon;
  final bool missed;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    if (!hasContact) {
      return Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: missed ? palette.dangerTint : palette.tint,
          shape: BoxShape.circle,
          border: Border.all(color: palette.outline.withValues(alpha: 0.5)),
        ),
        child: Icon(
          icon,
          size: 16,
          color: missed ? palette.danger : palette.textSecondary,
        ),
      );
    }
    final base = _avatarTone(palette, label);
    final foreground = base.computeLuminance() > 0.45
        ? const Color(0xFF1B1B1B)
        : const Color(0xFFFFFFFF);
    return Container(
      width: 38,
      height: 38,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color.lerp(base, Colors.white, 0.22)!, base],
        ),
      ),
      child: Text(
        _avatarInitial(label),
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: foreground,
        ),
      ),
    );
  }
}

/// 头像底色取自主题色，按名称稳定挑选，保证同一联系人颜色不变。
Color _avatarTone(AppPalette palette, String label) {
  final tones = <Color>[
    palette.main,
    palette.accent,
    palette.link,
    Color.lerp(palette.main, palette.accent, 0.5)!,
    Color.lerp(palette.accent, palette.link, 0.5)!,
  ];
  return tones[label.hashCode.abs() % tones.length];
}

String _avatarInitial(String label) {
  final trimmed = label.trim();
  if (trimmed.isEmpty) return '#';
  return trimmed.substring(0, 1).toUpperCase();
}

class _ConversationRow extends StatelessWidget {
  const _ConversationRow({
    super.key,
    required this.conversation,
    required this.contactName,
    required this.onTap,
    this.expanded = false,
    this.onToggle,
    this.onCopy,
    this.onCall,
    this.onAddContact,
    this.onEditContact,
    this.onBlock,
    this.blocked = false,
    this.onDelete,
    this.selecting = false,
    this.selected = false,
    this.onRowTap,
  });

  final SmsConversation conversation;
  final String? contactName;
  final VoidCallback onTap;
  final bool expanded;
  final VoidCallback? onToggle;
  final VoidCallback? onCopy;
  final VoidCallback? onCall;
  final VoidCallback? onAddContact;
  final VoidCallback? onEditContact;
  final VoidCallback? onBlock;
  final bool blocked;
  final VoidCallback? onDelete;
  final bool selecting;
  final bool selected;
  final VoidCallback? onRowTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = AppPalette.of(context);
    final unread = conversation.unread > 0;
    final hasNumber =
        expanded && normalizeSmsSender(conversation.address) != null;
    final name =
        contactName ??
        (conversation.address.isEmpty ? '—' : conversation.address);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          onTap: selecting ? onRowTap : onTap,
          onLongPress: selecting ? null : onToggle,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 11, 4, 11),
            child: Row(
              children: [
                _ConversationAvatar(
                  label: name,
                  hasContact: contactName != null,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w600,
                                letterSpacing: -0.1,
                                color: palette.text,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            formatPhoneSmsTime(conversation.date),
                            style: TextStyle(
                              fontSize: 12,
                              height: 1.2,
                              color: palette.mutedText,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              conversation.snippet,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                height: 1.35,
                                color: unread
                                    ? palette.text
                                    : palette.textSecondary,
                              ),
                            ),
                          ),
                          if (unread) ...[
                            const SizedBox(width: 8),
                            _UnreadBadge(count: conversation.unread),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                if (selecting)
                  _SelectCircle(
                    key: ValueKey(
                      'conversation-select-${conversation.threadId}',
                    ),
                    selected: selected,
                  )
                else
                  InkResponse(
                    key: ValueKey(
                      'conversation-expand-${conversation.threadId}',
                    ),
                    radius: 22,
                    customBorder: const CircleBorder(),
                    onTap: onToggle,
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: Icon(
                        expanded ? Icons.expand_less : Icons.expand_more,
                        size: 20,
                        color: palette.mutedText,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (expanded && !selecting) ...[
          Divider(
            height: 1,
            thickness: 1,
            indent: 14,
            endIndent: 14,
            color: palette.hairline,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                if (hasNumber) ...[
                  _CallActionIcon(
                    key: ValueKey(
                      'conversation-action-copy-${conversation.threadId}',
                    ),
                    icon: Icons.copy_outlined,
                    tooltip: l10n.phoneSmsCopyNumber,
                    color: palette.accent,
                    onPressed: onCopy!,
                  ),
                  _CallActionIcon(
                    key: ValueKey(
                      'conversation-action-call-${conversation.threadId}',
                    ),
                    icon: Icons.call,
                    tooltip: l10n.contactCall,
                    color: palette.link,
                    onPressed: onCall!,
                  ),
                ],
                contactName == null
                    ? _CallActionIcon(
                        key: ValueKey(
                          'conversation-action-add-${conversation.threadId}',
                        ),
                        icon: Icons.person_add_alt_1_outlined,
                        tooltip: l10n.phoneSmsAddContact,
                        color: palette.accent,
                        onPressed: onAddContact!,
                      )
                    : _CallActionIcon(
                        key: ValueKey(
                          'conversation-action-edit-${conversation.threadId}',
                        ),
                        icon: Icons.edit_outlined,
                        tooltip: l10n.contactEdit,
                        color: palette.accent,
                        onPressed: onEditContact!,
                      ),
                if (contactName == null && hasNumber)
                  _CallActionIcon(
                    key: ValueKey(
                      'conversation-action-block-${conversation.threadId}',
                    ),
                    icon: blocked ? Icons.remove_circle_outline : Icons.block,
                    tooltip: blocked
                        ? l10n.phoneSmsUnblock
                        : l10n.phoneSmsBlock,
                    color: blocked ? palette.mutedText : palette.accent,
                    onPressed: onBlock!,
                  ),
                _CallActionIcon(
                  key: ValueKey('conversation-delete-${conversation.threadId}'),
                  icon: Icons.delete_outline,
                  tooltip: l10n.phoneSmsDelete,
                  color: palette.danger,
                  background: palette.dangerTint,
                  onPressed: onDelete!,
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _ConversationAvatar extends StatelessWidget {
  const _ConversationAvatar({required this.label, required this.hasContact});

  final String label;
  final bool hasContact;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    if (!hasContact) {
      return Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: palette.tint,
          shape: BoxShape.circle,
          border: Border.all(color: palette.outline.withValues(alpha: 0.5)),
        ),
        child: Icon(Icons.sms_outlined, size: 19, color: palette.textSecondary),
      );
    }
    final base = _avatarTone(palette, label);
    final foreground = base.computeLuminance() > 0.45
        ? const Color(0xFF1B1B1B)
        : const Color(0xFFFFFFFF);
    return Container(
      width: 42,
      height: 42,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color.lerp(base, Colors.white, 0.22)!, base],
        ),
      ),
      child: Text(
        _avatarInitial(label),
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: foreground,
        ),
      ),
    );
  }
}

class _UnreadBadge extends StatelessWidget {
  const _UnreadBadge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      constraints: const BoxConstraints(minWidth: 20, minHeight: 20),
      padding: const EdgeInsets.symmetric(horizontal: 6),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: palette.accent,
        borderRadius: BorderRadius.circular(30),
      ),
      child: Text(
        '$count',
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 11,
          height: 1.1,
          fontWeight: FontWeight.w700,
          color: palette.onAccent,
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

  Future<void> _pickFromContacts() async {
    final l10n = AppLocalizations.of(context);
    final palette = AppPalette.of(context);
    List<ContactEntry> contacts = const [];
    var failed = false;
    try {
      contacts = await const ContactsService().listContacts();
    } on Exception {
      failed = true;
    }
    if (!mounted) return;
    final picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: palette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) {
        final entries = [
          for (final contact in contacts)
            for (final phone in contact.phones)
              (contact: contact, phone: phone),
        ];
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.6,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 8, 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.contacts,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: palette.text,
                          ),
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        icon: Icon(Icons.close, color: palette.mutedText),
                        onPressed: () => Navigator.pop(sheetContext),
                      ),
                    ],
                  ),
                ),
                if (entries.isEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                    child: Text(
                      failed ? l10n.contactsLoadFailed : l10n.contactsEmpty,
                      style: TextStyle(color: palette.mutedText),
                    ),
                  )
                else
                  Flexible(
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: entries.length,
                      itemBuilder: (context, index) {
                        final entry = entries[index];
                        final contact = entry.contact;
                        return ListTile(
                          leading: _ContactPickerAvatar(
                            label: contact.displayName,
                          ),
                          title: Text(
                            contact.displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: palette.text),
                          ),
                          subtitle: Text(
                            entry.phone,
                            style: TextStyle(color: palette.textSecondary),
                          ),
                          onTap: () => Navigator.pop(sheetContext, entry.phone),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
    if (picked != null && mounted) {
      _controller.text = picked;
      setState(() => _error = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = AppPalette.of(context);
    final radius = BorderRadius.circular(14);
    return AlertDialog(
      backgroundColor: palette.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      title: Text(
        l10n.phoneSmsNewSms,
        style: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w700,
          color: palette.text,
        ),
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
        style: TextStyle(color: palette.text),
        decoration: InputDecoration(
          hintText: l10n.phoneSmsRecipient,
          hintStyle: TextStyle(fontSize: 13.5, color: palette.mutedText),
          errorText: _error,
          suffixIcon: IconButton(
            icon: Icon(Icons.contacts_outlined, color: palette.mutedText),
            tooltip: l10n.contacts,
            onPressed: _pickFromContacts,
          ),
          filled: true,
          fillColor: palette.field,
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
            borderSide: BorderSide(color: palette.accent, width: 1.5),
          ),
          errorBorder: OutlineInputBorder(
            borderRadius: radius,
            borderSide: BorderSide(color: palette.danger, width: 1.2),
          ),
          focusedErrorBorder: OutlineInputBorder(
            borderRadius: radius,
            borderSide: BorderSide(color: palette.danger, width: 1.5),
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
          style: FilledButton.styleFrom(
            backgroundColor: palette.main,
            foregroundColor: palette.onMain,
          ),
          child: Text(l10n.confirm),
        ),
      ],
    );
  }
}

class _ContactPickerAvatar extends StatelessWidget {
  const _ContactPickerAvatar({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final trimmed = label.trim();
    final initial = trimmed.isEmpty
        ? '#'
        : trimmed.substring(0, 1).toUpperCase();
    return Container(
      width: 36,
      height: 36,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: palette.tint, shape: BoxShape.circle),
      child: Text(
        initial,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: palette.accent,
        ),
      ),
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
    return GlassSurface(borderRadius: 18, padding: padding, child: child);
  }
}

class _CountBadge extends StatelessWidget {
  const _CountBadge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      constraints: const BoxConstraints(minWidth: 22),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: palette.tint,
        borderRadius: BorderRadius.circular(30),
      ),
      child: Text(
        '$count',
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: palette.accent,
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
    final palette = AppPalette.of(context);
    return ColoredBox(
      color: palette.bg,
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
                  color: palette.tint,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Icon(icon, size: 30, color: palette.accent),
              ),
              const SizedBox(height: 16),
              Text(
                title,
                style: Theme.of(context).textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.w700),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                message,
                textAlign: TextAlign.center,
                style: palette.hintStyle,
              ),
              if (action != null) ...[const SizedBox(height: 16), action!],
            ],
          ),
        ),
      ),
    );
  }
}
