import 'dart:async';

import 'package:flutter/services.dart';
import 'package:intaroado/l10n/app_localizations.dart';
import 'package:intaroado/services/call_blocker_service.dart'
    show normalizePhoneNumber;
import 'package:intaroado/services/contacts_service.dart';
import 'package:intaroado/services/phone_attribution.dart';
import 'package:intaroado/services/phone_sms_service.dart';
import 'package:material_ui/material_ui.dart';

import '../services/app_theme.dart';
import './call_blocker.dart';
import './contacts.dart';
import './dial_pad.dart';
import './network_control.dart';
import './sms_thread.dart';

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

  bool _loading = true;
  bool _loadError = false;
  bool _refreshing = false;
  bool _busyRole = false;
  bool _hasMoreCalls = false;
  bool _loadingMoreCalls = false;
  bool _selecting = false;
  bool _deletingSelected = false;
  int _callTotal = 0;
  PhoneSmsState _state = const PhoneSmsState.initial();
  _Mode _mode = _Mode.call;
  final ValueNotifier<bool> _showFloatingDelete = ValueNotifier<bool>(false);
  final ValueNotifier<bool> _showBackToTop = ValueNotifier<bool>(false);
  final GlobalKey _cardDeleteKey = GlobalKey();
  final GlobalKey _listViewportKey = GlobalKey();
  final ScrollController _callScroll = ScrollController();
  final ScrollController _smsScroll = ScrollController();
  List<CallLogEntry> _calls = [];
  List<SmsConversation> _conversations = [];
  final Set<int> _selectedCallIds = <int>{};
  final Set<int> _selectedThreadIds = <int>{};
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
    Widget page = const ContactsPage();
    if (target.kind == ContactOpenTarget.kindContact) {
      final id = target.id;
      if (id != null && id > 0) page = ContactsPage(initialExpandedId: id);
    } else if (target.kind == ContactOpenTarget.kindEdit) {
      final id = target.id;
      if (id != null && id > 0) page = ContactEditPage(contactId: id);
    } else if (target.kind == ContactOpenTarget.kindInsert) {
      page = ContactEditPage(
        initialName: target.name,
        initialPhone: target.phone,
      );
    }
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => page));
    if (mounted) unawaited(_refresh());
  }

  Future<void> _openTarget(PhoneSmsOpenTarget target) async {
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
      await _openThreadById(threadId: threadId, address: address);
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
    if (!mounted) return;
    for (final conversation in conversations) {
      if (conversation.address == address) {
        await _openThread(conversation);
        return;
      }
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SmsThreadPage(
          address: address,
          contactName: _contactNames[address],
        ),
      ),
    );
    if (mounted) unawaited(_refresh());
  }

  Future<void> _load() async {
    try {
      final state = await _service.getState();
      final callPage = state.callLogGranted
          ? await _service.getCallLog(limit: _callPageSize)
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
      if (state.contactsGranted) {
        final contactNames = await _fetchContactNames(calls, conversations);
        if (!mounted) return;
        setState(() => _contactNames = contactNames);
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

  Future<void> _refresh() async {
    if (_refreshing || !mounted) return;
    setState(() => _refreshing = true);
    try {
      final state = await _service.getState();
      final callLimit = _calls.length > _callPageSize
          ? _calls.length
          : _callPageSize;
      final callPage = state.callLogGranted
          ? await _service.getCallLog(limit: callLimit)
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
      });
      if (state.contactsGranted) {
        final contactNames = await _fetchContactNames(calls, conversations);
        if (!mounted) return;
        setState(() => _contactNames = contactNames);
      }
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
    try {
      final page = await _service.getCallLog(
        offset: _calls.length,
        limit: _callPageSize,
      );
      if (!mounted) return;
      final existingIds = _calls.map((item) => item.id).toSet();
      final fresh = page.entries
          .where((entry) => !existingIds.contains(entry.id))
          .toList();
      final attributions = await _fetchAttributions(fresh);
      final contactNames = _state.contactsGranted
          ? await _fetchContactNames(fresh, const <SmsConversation>[])
          : const <String, String>{};
      if (!mounted) return;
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
      if (mounted) setState(() => _loadingMoreCalls = false);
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
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  bool _onListScroll(ScrollNotification notification) {
    if (_selecting) return false;
    final showTop = notification.metrics.pixels > 240;
    if (showTop != _showBackToTop.value) {
      _showBackToTop.value = showTop;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateFloatingDelete());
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
    final cardContext = _cardDeleteKey.currentContext;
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
    });
    _showFloatingDelete.value = false;
    _showBackToTop.value = false;
  }

  void _enterSelection() {
    setState(() {
      _selectedCallIds.clear();
      _selectedThreadIds.clear();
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
    final palette = AppPalette.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: palette.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(
          l10n.phoneSmsCallBackConfirm,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: palette.text,
          ),
        ),
        content: Text(
          number,
          style: TextStyle(
            fontSize: 15,
            color: palette.text,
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
            style: FilledButton.styleFrom(
              backgroundColor: palette.main,
              foregroundColor: palette.onMain,
            ),
            child: Text(l10n.phoneSmsCallBack),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) await _callNumber(number);
  }

  Future<void> _onCallLongPress(CallLogEntry entry) async {
    if (_contactNames[entry.number] != null) {
      await _confirmCallBack(entry.number);
      return;
    }
    await _chooseUnsavedAction(entry.number);
  }

  Future<void> _chooseUnsavedAction(String number) async {
    final l10n = AppLocalizations.of(context);
    final palette = AppPalette.of(context);
    final action = await showDialog<_UnsavedCallAction>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: palette.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(
          l10n.phoneSmsUnsavedNumber,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: palette.text,
          ),
        ),
        content: Text(
          number,
          style: TextStyle(
            fontSize: 15,
            color: palette.text,
            letterSpacing: 0.3,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(l10n.cancel),
          ),
          TextButton(
            key: const ValueKey('call-unsaved-callback'),
            onPressed: () =>
                Navigator.pop(dialogContext, _UnsavedCallAction.callBack),
            child: Text(l10n.phoneSmsCallBack),
          ),
          FilledButton(
            key: const ValueKey('call-unsaved-save'),
            onPressed: () =>
                Navigator.pop(dialogContext, _UnsavedCallAction.save),
            style: FilledButton.styleFrom(
              backgroundColor: palette.main,
              foregroundColor: palette.onMain,
            ),
            child: Text(l10n.phoneSmsSaveContact),
          ),
        ],
      ),
    );
    if (action == null || !mounted) return;
    if (action == _UnsavedCallAction.callBack) {
      await _callNumber(number);
      return;
    }
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => ContactEditPage(initialPhone: number),
      ),
    );
    if (saved == true && mounted) unawaited(_refresh());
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
        setState(() {
          _calls.removeWhere((item) => item.id == entry.id);
          if (_callTotal > 0) _callTotal--;
        });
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

  Future<void> _openThread(SmsConversation conversation) {
    return _openThreadById(
      threadId: conversation.threadId,
      address: conversation.address,
    );
  }

  Future<void> _openThreadById({
    required int threadId,
    required String address,
  }) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SmsThreadPage(
          threadId: threadId,
          address: address,
          contactName: _contactNames[address],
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
        builder: (_) =>
            SmsThreadPage(address: number, contactName: _contactNames[number]),
      ),
    );
    if (mounted) unawaited(_refresh());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = AppPalette.of(context);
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
    final onHero = palette.main.computeLuminance() > 0.45
        ? Brightness.dark
        : Brightness.light;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      sized: false,
      value: SystemUiOverlayStyle(
        statusBarIconBrightness: onHero,
        statusBarBrightness: onHero == Brightness.dark
            ? Brightness.light
            : Brightness.dark,
      ),
      child: ColoredBox(
        color: palette.bg,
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
                                child: _mode == _Mode.call
                                    ? _buildCallTab(l10n)
                                    : _buildSmsTab(l10n),
                              ),
                            ),
                            Positioned(
                              left: 0,
                              right: 0,
                              bottom: 30,
                              child: Center(child: _buildComposeButton(l10n)),
                            ),
                            Positioned(
                              right: 16,
                              bottom: 100,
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
                              bottom: 36,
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
          colors: [
            AppPalette.of(context).main,
            AppPalette.of(context).heroEnd,
          ],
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
          tooltip: allSelected ? l10n.phoneSmsDeselectAll : l10n.phoneSmsSelectAll,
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

  Widget? _buildCardDeleteButton(AppLocalizations l10n) {
    if (_loading || _selecting || !_hasSelectableItems) return null;
    final palette = AppPalette.of(context);
    return KeyedSubtree(
      key: _cardDeleteKey,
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

  Widget _buildCallTab(AppLocalizations l10n) {
    final palette = AppPalette.of(context);
    if (_loading) return const SizedBox.shrink();
    return ListView(
      controller: _callScroll,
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
          _SectionCard(
            icon: Icons.history,
            title: l10n.phoneSmsCallLog,
            badge: _calls.isEmpty
                ? null
                : (_callTotal > 0 ? _callTotal : _calls.length),
            trailing: _buildCardDeleteButton(l10n),
            child: _calls.isEmpty
                ? Text(l10n.phoneSmsNoCalls, style: palette.hintStyle)
                : Column(
                    children: [
                      for (final entry in _calls)
                        if (_selecting)
                          _CallLogRow(
                            key: ValueKey('call-select-row-${entry.id}'),
                            entry: entry,
                            contactName: _contactNames[entry.number],
                            attribution: _attributions[entry.number],
                            onTap: () => _toggleSelected(entry.id),
                            onLongPress: () {},
                            selecting: true,
                            selected: _selectedCallIds.contains(entry.id),
                            onRowTap: () => _toggleSelected(entry.id),
                          )
                        else
                          _SwipeToDelete(
                            key: ValueKey('call-swipe-${entry.id}'),
                            deleteKey: ValueKey('call-delete-${entry.id}'),
                            onDelete: () => _deleteCall(entry),
                            child: _CallLogRow(
                              entry: entry,
                              contactName: _contactNames[entry.number],
                              attribution: _attributions[entry.number],
                              onTap: () => _callNumber(entry.number),
                              onLongPress: () => _onCallLongPress(entry),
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
    final palette = AppPalette.of(context);
    if (_loading) return const SizedBox.shrink();
    return ListView(
      controller: _smsScroll,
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
          _SectionCard(
            icon: Icons.forum_outlined,
            title: l10n.phoneSmsConversations,
            badge: _conversations.isEmpty ? null : _conversations.length,
            trailing: _buildCardDeleteButton(l10n),
            child: _conversations.isEmpty
                ? Text(l10n.phoneSmsNoConversations, style: palette.hintStyle)
                : Column(
                    children: [
                      for (final conversation in _conversations)
                        if (_selecting)
                          _ConversationRow(
                            key: ValueKey(
                              'conversation-select-row-${conversation.threadId}',
                            ),
                            conversation: conversation,
                            contactName: _contactNames[conversation.address],
                            onTap: () =>
                                _toggleSelected(conversation.threadId),
                            selecting: true,
                            selected: _selectedThreadIds.contains(
                              conversation.threadId,
                            ),
                            onRowTap: () =>
                                _toggleSelected(conversation.threadId),
                          )
                        else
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
                              contactName: _contactNames[conversation.address],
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

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.icon,
    required this.title,
    this.badge,
    this.trailing,
    required this.child,
  });

  final IconData icon;
  final String title;
  final int? badge;
  final Widget? trailing;
  final Widget child;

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
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        title,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: palette.text,
                        ),
                      ),
                    ),
                    if (badge != null && badge! > 0) ...[
                      const SizedBox(width: 8),
                      _CountBadge(count: badge!),
                    ],
                  ],
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: 8),
                trailing!,
              ],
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
        velocity < -150 || (velocity <= 150 && _offset < -_actionWidth / 2);
    setState(() {
      _dragging = false;
      _offset = open ? -_actionWidth : 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = AppPalette.of(context);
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
              color: palette.solidDanger,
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
                child: ColoredBox(color: palette.surface, child: widget.child),
              ),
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

class _CallLogRow extends StatelessWidget {
  const _CallLogRow({
    super.key,
    required this.entry,
    required this.contactName,
    required this.attribution,
    required this.onTap,
    required this.onLongPress,
    this.selecting = false,
    this.selected = false,
    this.onRowTap,
  });

  final CallLogEntry entry;
  final String? contactName;
  final PhoneAttribution? attribution;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final bool selecting;
  final bool selected;
  final VoidCallback? onRowTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = AppPalette.of(context);
    final (icon, color, label) = switch (entry.type) {
      CallLogEntry.typeOutgoing => (
        Icons.call_made,
        palette.link,
        l10n.phoneSmsOutgoing,
      ),
      CallLogEntry.typeMissed => (
        Icons.call_missed,
        palette.danger,
        l10n.phoneSmsMissed,
      ),
      CallLogEntry.typeRejected => (
        Icons.call_end,
        palette.danger,
        l10n.phoneSmsMissed,
      ),
      CallLogEntry.typeBlocked => (
        Icons.block,
        palette.danger,
        l10n.phoneSmsMissed,
      ),
      _ => (Icons.call_received, palette.link, l10n.phoneSmsIncoming),
    };
    final parts = <String>[label];
    if (contactName != null) parts.add(entry.number);
    if (attribution != null) parts.add(attribution!.label);
    parts.add(formatPhoneSmsTime(entry.date));
    if (entry.duration > 0) parts.add(_formatDuration(entry.duration));
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: selecting ? onRowTap : null,
      onLongPress: selecting ? null : onLongPress,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: palette.field,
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
                    contactName ?? entry.number,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: palette.text,
                      letterSpacing: 0.3,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    parts.join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, color: palette.mutedText),
                  ),
                ],
              ),
            ),
            if (selecting)
              _SelectCircle(
                key: ValueKey('call-select-${entry.id}'),
                selected: selected,
              )
            else
              InkResponse(
                key: ValueKey('call-callback-${entry.id}'),
                radius: 20,
                customBorder: const CircleBorder(),
                onTap: onTap,
                onLongPress: onLongPress,
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: Icon(Icons.call, size: 17, color: palette.link),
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
  const _ConversationRow({
    super.key,
    required this.conversation,
    required this.contactName,
    required this.onTap,
    this.selecting = false,
    this.selected = false,
    this.onRowTap,
  });

  final SmsConversation conversation;
  final String? contactName;
  final VoidCallback onTap;
  final bool selecting;
  final bool selected;
  final VoidCallback? onRowTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final unread = conversation.unread > 0;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: selecting ? onRowTap : onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: palette.field,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(Icons.sms_outlined, size: 16, color: palette.accent),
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
                          contactName ??
                              (conversation.address.isEmpty
                                  ? '—'
                                  : conversation.address),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: palette.text,
                            letterSpacing: 0.3,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        formatPhoneSmsTime(conversation.date),
                        style: TextStyle(
                          fontSize: 11,
                          color: palette.mutedText,
                        ),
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
                            color: unread
                                ? palette.text
                                : palette.textSecondary,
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
                            color: palette.solidDanger,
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
            if (selecting)
              _SelectCircle(
                key: ValueKey(
                  'conversation-select-${conversation.threadId}',
                ),
                selected: selected,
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

class _Surface extends StatelessWidget {
  const _Surface({
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.outline.withValues(alpha: 0.7)),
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

enum _UnsavedCallAction { callBack, save }
