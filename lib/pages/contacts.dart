import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:intaroado/l10n/app_localizations.dart';
import 'package:intaroado/services/call_blocker_service.dart'
    show normalizePhoneNumber;
import 'package:intaroado/services/contacts_service.dart';
import 'package:intaroado/services/phone_sms_service.dart';
import 'package:material_ui/material_ui.dart';

import '../services/app_theme.dart';
import '../widgets/app_toast.dart';
import '../widgets/glass.dart';
import './sms_thread.dart';

Future<bool?> showContactEditor(BuildContext context, ContactEditPage editor) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.42),
    builder: (_) => editor,
  );
}

Future<bool> showEditContactForNumber(
  BuildContext context,
  String rawNumber, {
  String? contactName,
}) async {
  final number = normalizePhoneNumber(rawNumber);
  ContactEntry? match;
  try {
    final contacts = await const ContactsService().listContacts();
    for (final contact in contacts) {
      if (!contact.phones.any(
        (phone) => number == null
            ? phone == rawNumber.trim()
            : normalizePhoneNumber(phone) == number,
      )) {
        continue;
      }
      // 同一个号码可能存了多次，优先打开当前显示的联系人。
      match ??= contact;
      if (contact.name == contactName) {
        match = contact;
        break;
      }
    }
  } on PlatformException {
    // 无法读取通讯录时，与联系人已删除的情况统一提示。
  } on MissingPluginException {
    // 当前平台没有通讯录服务。
  }
  if (!context.mounted) return false;
  if (match == null) {
    AppToast.show(context, AppLocalizations.of(context).contactsMissing);
    return false;
  }
  final saved = await showContactEditor(
    context,
    ContactEditPage(contactId: match.id),
  );
  return saved == true;
}

Future<bool> showAddToExistingContact(
  BuildContext context,
  String number,
) async {
  final phone = number.trim();
  if (phone.isEmpty) return false;
  final saved = await Navigator.of(context).push<bool>(
    MaterialPageRoute(builder: (_) => ContactsPage._addNumber(phone)),
  );
  return saved == true;
}

class ContactsPage extends StatefulWidget {
  const ContactsPage({super.key, this.initialExpandedId}) : _numberToAdd = null;

  const ContactsPage._addNumber(this._numberToAdd) : initialExpandedId = null;

  final int? initialExpandedId;
  final String? _numberToAdd;

  @override
  State<ContactsPage> createState() => _ContactsPageState();
}

class _ContactsPageState extends State<ContactsPage>
    with WidgetsBindingObserver {
  static const _service = ContactsService();
  static const _phoneService = PhoneSmsService();

  final TextEditingController _search = TextEditingController();
  final ScrollController _scroll = ScrollController();
  final GlobalKey _expandedKey = GlobalKey();
  bool _loading = true;
  bool _loadError = false;
  bool _supported = ContactsService.isSupportedPlatform;
  ContactsState _state = const ContactsState.initial();
  List<ContactEntry> _contacts = [];
  String _query = '';
  int? _expandedId;
  bool _pendingReveal = false;
  int _revealAttempts = 0;

  @override
  void initState() {
    super.initState();
    _expandedId = widget.initialExpandedId;
    _pendingReveal = _expandedId != null;
    if (ContactsService.isSupportedPlatform) {
      WidgetsBinding.instance.addObserver(this);
      unawaited(_load());
    } else {
      _loading = false;
      _pendingReveal = false;
    }
  }

  @override
  void dispose() {
    if (ContactsService.isSupportedPlatform) {
      WidgetsBinding.instance.removeObserver(this);
    }
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refresh());
    }
  }

  Future<void> _load() async {
    try {
      final state = await _service.getState();
      final contacts = state.readGranted
          ? await _service.listContacts()
          : <ContactEntry>[];
      if (!mounted) return;
      setState(() {
        _supported = state.supported;
        _state = state;
        _contacts = contacts;
        _loading = false;
        _loadError = false;
        _expandedId = _resolveExpanded(contacts, state.readGranted);
      });
      _syncReveal(state.readGranted);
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
    if (!_supported || !mounted) return;
    try {
      final state = await _service.getState();
      final contacts = state.readGranted
          ? await _service.listContacts()
          : <ContactEntry>[];
      if (!mounted) return;
      setState(() {
        _state = state;
        _contacts = contacts;
        _expandedId = _resolveExpanded(contacts, state.readGranted);
      });
      _syncReveal(state.readGranted);
    } on PlatformException {
      // Keep the last known contacts.
    } on MissingPluginException {
      // Keep the last known contacts.
    } catch (_) {
      // Keep the last known contacts.
    }
  }

  int? _resolveExpanded(List<ContactEntry> contacts, bool loadedList) {
    final id = _expandedId;
    if (id == null) return null;
    if (!loadedList) return id;
    return contacts.any((contact) => contact.id == id) ? id : null;
  }

  void _syncReveal(bool loadedList) {
    if (!_pendingReveal) return;
    if (_expandedId == null) {
      _pendingReveal = false;
      _revealAttempts = 0;
    } else if (loadedList) {
      _revealInitial();
    }
  }

  void _revealInitial() {
    if (!_pendingReveal) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_pendingReveal) return;
      final ctx = _expandedKey.currentContext;
      if (ctx != null) {
        _pendingReveal = false;
        _revealAttempts = 0;
        unawaited(
          Scrollable.ensureVisible(
            ctx,
            alignment: 0.06,
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
          ),
        );
        return;
      }
      final id = _expandedId;
      final index = id == null
          ? -1
          : _visibleContacts.indexWhere((contact) => contact.id == id);
      if (index <= 0 || _revealAttempts >= 2 || !_scroll.hasClients) {
        _pendingReveal = false;
        _revealAttempts = 0;
        return;
      }
      _revealAttempts++;
      final offset = (10 + index * 76.0).clamp(
        0.0,
        _scroll.position.maxScrollExtent,
      );
      _scroll.jumpTo(offset);
      _revealInitial();
    });
  }

  void _showSnack(String message) {
    if (!mounted) return;
    AppToast.show(context, message);
  }

  Future<void> _grantRead() async {
    final l10n = AppLocalizations.of(context);
    try {
      final state = await _service.requestPermissions('read');
      if (!mounted) return;
      setState(() => _state = state);
      await _refresh();
    } on PlatformException {
      if (mounted) _showSnack(l10n.contactsLoadFailed);
    } on MissingPluginException {
      if (mounted) _showSnack(l10n.contactsLoadFailed);
    }
  }

  void _toggleExpanded(ContactEntry contact) {
    final expanding = _expandedId != contact.id;
    setState(() {
      _expandedId = expanding ? contact.id : null;
      _pendingReveal = false;
      _revealAttempts = 0;
    });
    if (!expanding) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _expandedId != contact.id) return;
      final ctx = _expandedKey.currentContext;
      if (ctx == null) return;
      unawaited(
        Scrollable.ensureVisible(
          ctx,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
        ),
      );
    });
  }

  Future<void> _call(String number) async {
    final l10n = AppLocalizations.of(context);
    try {
      await _phoneService.requestPermissions('call');
      await _phoneService.dial(number);
    } on PlatformException {
      if (mounted) _showSnack(l10n.contactCallFailed);
    } on MissingPluginException {
      if (mounted) _showSnack(l10n.contactCallFailed);
    } catch (_) {
      if (mounted) _showSnack(l10n.contactCallFailed);
    }
  }

  Future<void> _message(ContactEntry contact, String phone) async {
    final address = normalizePhoneNumber(phone) ?? phone.trim();
    if (address.isEmpty) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SmsThreadPage(
          address: address,
          contactName: contact.name.isNotEmpty ? contact.name : null,
        ),
      ),
    );
    if (mounted) unawaited(_refresh());
  }

  Future<void> _edit(ContactEntry contact) async {
    await showContactEditor(context, ContactEditPage(contactId: contact.id));
    if (mounted) unawaited(_refresh());
  }

  Future<void> _selectContact(ContactEntry contact) async {
    FocusScope.of(context).unfocus();
    final saved = await showContactEditor(
      context,
      ContactEditPage(contactId: contact.id, initialPhone: widget._numberToAdd),
    );
    if (mounted && saved == true) Navigator.of(context).pop(true);
  }

  Future<void> _delete(ContactEntry contact) async {
    final l10n = AppLocalizations.of(context);
    final palette = AppPalette.of(context);
    final name = contact.displayName;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: palette.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(
          l10n.contactDeleteTitle,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: palette.text,
          ),
        ),
        content: Text(
          l10n.contactDeleteConfirm(name),
          style: TextStyle(color: palette.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            key: const ValueKey('contact-delete-confirm'),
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
      final state = await _service.requestPermissions('write');
      if (!mounted) return;
      if (!state.writeGranted) {
        _showSnack(l10n.contactsPermWriteDenied);
        return;
      }
      await _service.deleteContact(contact.id);
      if (!mounted) return;
      setState(() {
        if (_expandedId == contact.id) _expandedId = null;
        _contacts = _contacts.where((item) => item.id != contact.id).toList();
      });
      unawaited(_refresh());
    } on PlatformException {
      if (mounted) _showSnack(l10n.contactDeleteFailed);
    } on MissingPluginException {
      if (mounted) _showSnack(l10n.contactDeleteFailed);
    } catch (_) {
      if (mounted) _showSnack(l10n.contactDeleteFailed);
    }
  }

  Future<void> _openCreate() async {
    await showContactEditor(context, const ContactEditPage());
    if (mounted) unawaited(_refresh());
  }

  List<ContactEntry> get _visibleContacts {
    final query = _query.trim().toLowerCase();
    if (query.isEmpty) return _contacts;
    final digits = query.replaceAll(RegExp(r'[^0-9]'), '');
    return _contacts.where((contact) {
      if (contact.displayName.toLowerCase().contains(query)) return true;
      for (final phone in contact.phones) {
        if (phone.toLowerCase().contains(query)) return true;
        if (digits.isNotEmpty &&
            phone.replaceAll(RegExp(r'[^0-9]'), '').contains(digits)) {
          return true;
        }
      }
      return false;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = AppPalette.of(context);
    final canAdd =
        widget._numberToAdd == null &&
        ContactsService.isSupportedPlatform &&
        !_loading &&
        !_loadError &&
        _state.readGranted;
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: canAdd
          ? FloatingActionButton(
              key: const ValueKey('contacts-add'),
              heroTag: 'contacts-add',
              tooltip: l10n.contactsAdd,
              backgroundColor: palette.main,
              foregroundColor: palette.onMain,
              elevation: 6,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              onPressed: _openCreate,
              child: const Icon(Icons.person_add_alt_1),
            )
          : null,
      body: _buildBody(context, l10n, palette),
    );
  }

  Widget _buildBody(
    BuildContext context,
    AppLocalizations l10n,
    AppPalette palette,
  ) {
    final view = View.of(context);
    final statusBar = view.padding.top / view.devicePixelRatio;
    final showSearch =
        _supported && !_loading && !_loadError && _state.readGranted;
    return Stack(
      fit: StackFit.expand,
      children: [
        GlassBackdrop(palette: palette),
        AnnotatedRegion<SystemUiOverlayStyle>(
          sized: false,
          value: AppPalette.overlayFor(palette.main),
          child: SafeArea(
            top: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Column(
                  children: [
                    _buildHero(l10n, palette, statusBar, showSearch),
                    Expanded(child: _buildContent(l10n, palette)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHero(
    AppLocalizations l10n,
    AppPalette palette,
    double statusBar,
    bool showSearch,
  ) {
    final canPop = Navigator.of(context).canPop();
    final showCount = _supported && !_loading && !_loadError;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [palette.main, palette.heroEnd],
        ),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      padding: EdgeInsets.fromLTRB(12, statusBar + 8, 12, showSearch ? 16 : 14),
      child: Column(
        children: [
          Row(
            children: [
              if (canPop)
                IconButton(
                  key: const ValueKey('contacts-back'),
                  tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: Icon(Icons.arrow_back, color: palette.onMain),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 36,
                    minHeight: 36,
                  ),
                  visualDensity: VisualDensity.compact,
                ),
              if (canPop) const SizedBox(width: 2),
              Expanded(
                child: Text(
                  widget._numberToAdd == null
                      ? l10n.contacts
                      : l10n.phoneSmsUpdateContact,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                    color: palette.onMain,
                  ),
                ),
              ),
              if (showCount && _state.readGranted)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Text(
                    l10n.contactsCountShort(_visibleContacts.length),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: palette.onMain.withValues(alpha: 0.58),
                    ),
                  ),
                ),
            ],
          ),
          if (showSearch) ...[
            const SizedBox(height: 10),
            Container(
              height: 42,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: palette.onMain.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: palette.onMain.withValues(alpha: 0.28),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.search,
                    size: 19,
                    color: palette.onMain.withValues(alpha: 0.82),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      key: const ValueKey('contacts-search'),
                      controller: _search,
                      onChanged: (value) => setState(() => _query = value),
                      style: TextStyle(fontSize: 14, color: palette.onMain),
                      cursorColor: palette.onMain,
                      decoration: InputDecoration(
                        hintText: l10n.contactSearchHint,
                        hintStyle: TextStyle(
                          fontSize: 13.5,
                          color: palette.onMain.withValues(alpha: 0.72),
                        ),
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  ),
                  if (_query.isNotEmpty)
                    InkWell(
                      key: const ValueKey('contacts-search-clear'),
                      onTap: () {
                        _search.clear();
                        setState(() => _query = '');
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Icon(
                          Icons.close,
                          size: 17,
                          color: palette.onMain.withValues(alpha: 0.82),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildContent(AppLocalizations l10n, AppPalette palette) {
    if (!ContactsService.isSupportedPlatform) {
      return _EmptyState(
        icon: Icons.contacts_outlined,
        message: l10n.contactsAndroidOnly,
      );
    }
    if (_loading) {
      return Center(child: CircularProgressIndicator(color: palette.accent));
    }
    if (_loadError) {
      return _EmptyState(
        icon: Icons.cloud_off_outlined,
        message: l10n.contactsLoadFailed,
        action: FilledButton(
          key: const ValueKey('contacts-retry'),
          onPressed: _retry,
          style: FilledButton.styleFrom(
            backgroundColor: palette.main,
            foregroundColor: palette.onMain,
          ),
          child: Text(l10n.callBlockerRetry),
        ),
      );
    }
    if (!_supported) {
      return _EmptyState(
        icon: Icons.contacts_outlined,
        message: l10n.contactsAndroidOnly,
      );
    }
    if (!_state.readGranted) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
        children: [
          _NoticeCard(
            icon: Icons.contacts_outlined,
            title: l10n.contactsPermTitle,
            body: l10n.contactsPermBody,
            actionLabel: l10n.phoneSmsPermAction,
            actionKey: const ValueKey('contacts-permission-grant'),
            onPressed: _grantRead,
          ),
        ],
      );
    }
    final visible = _visibleContacts;
    final Widget list;
    if (visible.isEmpty) {
      list = _EmptyState(
        icon: Icons.person_search_outlined,
        message: _contacts.isEmpty
            ? l10n.contactsEmpty
            : l10n.contactsNoMatches,
      );
    } else {
      list = ListView.separated(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
        itemCount: visible.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final contact = visible[index];
          final picking = widget._numberToAdd != null;
          final expanded = _expandedId == contact.id;
          return KeyedSubtree(
            key: expanded ? _expandedKey : null,
            child: _ContactRow(
              contact: contact,
              expanded: expanded,
              picking: picking,
              onTap: picking
                  ? () => _selectContact(contact)
                  : () => _toggleExpanded(contact),
              onCall: (phone) => unawaited(_call(phone)),
              onMessage: (phone) => unawaited(_message(contact, phone)),
              onEdit: () => unawaited(_edit(contact)),
              onDelete: () => unawaited(_delete(contact)),
            ),
          );
        },
      );
    }
    return list;
  }
}

class ContactEditPage extends StatefulWidget {
  const ContactEditPage({
    super.key,
    this.contactId,
    this.initialName,
    this.initialPhone,
  });

  final int? contactId;
  final String? initialName;
  final String? initialPhone;

  @override
  State<ContactEditPage> createState() => _ContactEditPageState();
}

class _ContactEditPageState extends State<ContactEditPage> {
  static const _service = ContactsService();

  final TextEditingController _name = TextEditingController();
  final List<TextEditingController> _phones = [];
  List<String> _existingPhones = const [];
  bool _loading = false;
  bool _missing = false;
  bool _saving = false;
  String? _nameError;

  bool get _editing => widget.contactId != null;

  @override
  void initState() {
    super.initState();
    if (_editing) {
      _loading = true;
      unawaited(_loadContact());
    } else {
      _name.text = widget.initialName?.trim() ?? '';
      _phones.add(
        TextEditingController(text: widget.initialPhone?.trim() ?? ''),
      );
    }
  }

  @override
  void dispose() {
    _name.dispose();
    for (final controller in _phones) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _loadContact() async {
    try {
      final contact = await _service.getContact(widget.contactId!);
      if (!mounted) return;
      if (contact == null) {
        setState(() {
          _loading = false;
          _missing = true;
        });
        return;
      }
      _disposePhones();
      _name.text = contact.name;
      _existingPhones = contact.phones;
      for (final phone in _existingPhones) {
        _phones.add(TextEditingController(text: phone));
      }
      final extra = widget.initialPhone?.trim() ?? '';
      final normalized = normalizePhoneNumber(extra) ?? extra;
      if (extra.isNotEmpty &&
          !_existingPhones.any(
            (phone) => (normalizePhoneNumber(phone) ?? phone) == normalized,
          )) {
        _phones.add(TextEditingController(text: extra));
      }
      if (_phones.isEmpty) _phones.add(TextEditingController());
      setState(() => _loading = false);
    } on PlatformException {
      if (mounted) {
        setState(() {
          _loading = false;
          _missing = true;
        });
      }
    } on MissingPluginException {
      if (mounted) {
        setState(() {
          _loading = false;
          _missing = true;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _missing = true;
        });
      }
    }
  }

  void _disposePhones() {
    for (final controller in _phones) {
      controller.dispose();
    }
    _phones.clear();
  }

  void _addPhone() {
    setState(() => _phones.add(TextEditingController()));
  }

  void _removePhone(int index) {
    if (_phones.length <= 1) return;
    setState(() {
      _phones.removeAt(index).dispose();
    });
  }

  void _showSnack(String message) {
    if (!mounted) return;
    AppToast.show(context, message);
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _nameError = l10n.contactNameRequired);
      return;
    }
    final phones = <String>[];
    for (final controller in _phones) {
      final phone = controller.text.trim();
      if (phone.isEmpty) continue;
      if (!_existingPhones.contains(phone) && !_validPhone(phone)) {
        _showSnack(l10n.phoneSmsNumberInvalid);
        return;
      }
      if (!phones.contains(phone)) phones.add(phone);
    }
    if (_saving) return;
    setState(() {
      _saving = true;
      _nameError = null;
    });
    try {
      final state = await _service.requestPermissions('write');
      if (!mounted) return;
      if (!state.writeGranted) {
        setState(() => _saving = false);
        _showSnack(l10n.contactsPermWriteDenied);
        return;
      }
      final saved = await _service.saveContact(
        id: widget.contactId,
        name: name,
        phones: phones,
      );
      if (!mounted) return;
      if (saved == null) {
        setState(() => _saving = false);
        _showSnack(l10n.contactSaveFailed);
        return;
      }
      Navigator.of(context).pop(true);
    } on PlatformException {
      if (mounted) {
        setState(() => _saving = false);
        _showSnack(l10n.contactSaveFailed);
      }
    } on MissingPluginException {
      if (mounted) {
        setState(() => _saving = false);
        _showSnack(l10n.contactSaveFailed);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        _showSnack(l10n.contactSaveFailed);
      }
    }
  }

  bool _validPhone(String phone) {
    if (!RegExp(r'^[0-9+\-() ]+$').hasMatch(phone)) return false;
    return RegExp(r'[0-9]').hasMatch(phone);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = AppPalette.of(context);
    final topFill = Color.lerp(
      palette.surface,
      Colors.white,
      palette.isDark ? 0.08 : 0.35,
    )!.withValues(alpha: palette.isDark ? 0.82 : 0.88);
    final bodyFill = palette.surface.withValues(
      alpha: palette.isDark ? 0.86 : 0.90,
    );
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [topFill, bodyFill],
              ),
              border: Border(top: BorderSide(color: palette.glassBorder)),
            ),
            child: Material(
              type: MaterialType.transparency,
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(height: 10),
                    Container(
                      width: 40,
                      height: 5,
                      decoration: BoxDecoration(
                        color: palette.outline.withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                    Flexible(
                      child: Center(
                        heightFactor: 1,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 640),
                          child: _buildContent(l10n, palette),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildContent(AppLocalizations l10n, AppPalette palette) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            _editing ? l10n.contactEditTitle : l10n.contactsAdd,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
              color: palette.text,
            ),
          ),
          const SizedBox(height: 16),
          if (_loading)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 28),
              child: Center(
                child: CircularProgressIndicator(color: palette.accent),
              ),
            )
          else if (_missing)
            _SheetNotice(
              icon: Icons.person_off_outlined,
              message: l10n.contactsMissing,
            )
          else if (!ContactsService.isSupportedPlatform)
            _SheetNotice(
              icon: Icons.contacts_outlined,
              message: l10n.contactsAndroidOnly,
            )
          else ...[
            _FormLabel(text: l10n.contactNameLabel),
            const SizedBox(height: 8),
            TextField(
              key: const ValueKey('contact-name-input'),
              controller: _name,
              onChanged: (_) {
                if (_nameError != null) setState(() => _nameError = null);
              },
              textInputAction: TextInputAction.next,
              style: TextStyle(fontSize: 15, color: palette.text),
              decoration: _decoration(
                palette,
                hint: l10n.contactNameHint,
                error: _nameError,
              ),
            ),
            const SizedBox(height: 14),
            _FormLabel(text: l10n.contactPhoneLabel),
            const SizedBox(height: 8),
            for (var i = 0; i < _phones.length; i++) ...[
              if (i > 0) const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextField(
                      key: ValueKey('contact-phone-input-$i'),
                      controller: _phones[i],
                      keyboardType: TextInputType.phone,
                      textInputAction: i == _phones.length - 1
                          ? TextInputAction.done
                          : TextInputAction.next,
                      style: TextStyle(fontSize: 15, color: palette.text),
                      decoration: _decoration(
                        palette,
                        hint: l10n.contactPhoneHint,
                      ),
                    ),
                  ),
                  if (_phones.length > 1) ...[
                    const SizedBox(width: 4),
                    IconButton(
                      key: ValueKey('contact-phone-remove-$i'),
                      tooltip: l10n.contactRemovePhone,
                      onPressed: () => _removePhone(i),
                      icon: Icon(
                        Icons.remove_circle_outline,
                        size: 21,
                        color: palette.mutedText,
                      ),
                    ),
                  ],
                ],
              ),
            ],
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: const ValueKey('contact-add-phone'),
                onPressed: _addPhone,
                icon: const Icon(Icons.add, size: 18),
                label: Text(l10n.contactAddPhone),
                style: TextButton.styleFrom(
                  foregroundColor: palette.link,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(child: _buildCancelButton(l10n, palette)),
                const SizedBox(width: 10),
                Expanded(child: _buildSaveButton(l10n, palette)),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCancelButton(AppLocalizations l10n, AppPalette palette) {
    return SizedBox(
      height: 46,
      child: OutlinedButton(
        key: const ValueKey('contact-cancel'),
        onPressed: _saving ? null : () => Navigator.of(context).maybePop(),
        style: OutlinedButton.styleFrom(
          foregroundColor: palette.textSecondary,
          backgroundColor: palette.field,
          side: BorderSide(color: palette.outline.withValues(alpha: 0.7)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: Text(
          l10n.cancel,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }

  Widget _buildSaveButton(AppLocalizations l10n, AppPalette palette) {
    return SizedBox(
      height: 46,
      child: FilledButton(
        key: const ValueKey('contact-save'),
        onPressed: _saving ? null : _save,
        style: FilledButton.styleFrom(
          backgroundColor: palette.main,
          foregroundColor: palette.onMain,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: _saving
            ? SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: palette.onMain,
                ),
              )
            : Text(
                l10n.contactSave,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
      ),
    );
  }

  InputDecoration _decoration(
    AppPalette palette, {
    required String hint,
    String? error,
  }) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide.none,
    );
    return InputDecoration(
      hintText: hint,
      errorText: error,
      filled: true,
      fillColor: palette.field,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      hintStyle: TextStyle(fontSize: 14, color: palette.mutedText),
      border: border,
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: palette.outline.withValues(alpha: 0.5)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: palette.accent, width: 1.3),
      ),
      errorBorder: border,
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: palette.solidDanger, width: 1.3),
      ),
    );
  }
}

class _FormLabel extends StatelessWidget {
  const _FormLabel({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Text(
      text,
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.3,
        color: palette.textSecondary,
      ),
    );
  }
}

class _SheetNotice extends StatelessWidget {
  const _SheetNotice({required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 18),
      child: Row(
        children: [
          Icon(icon, size: 20, color: palette.mutedText),
          const SizedBox(width: 12),
          Expanded(child: Text(message, style: palette.hintStyle)),
        ],
      ),
    );
  }
}

class _ContactRow extends StatelessWidget {
  const _ContactRow({
    required this.contact,
    required this.expanded,
    required this.picking,
    required this.onTap,
    required this.onCall,
    required this.onMessage,
    required this.onEdit,
    required this.onDelete,
  });

  final ContactEntry contact;
  final bool expanded;
  final bool picking;
  final VoidCallback onTap;
  final ValueChanged<String> onCall;
  final ValueChanged<String> onMessage;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = AppPalette.of(context);
    final title = contact.name.isNotEmpty
        ? contact.name
        : (contact.phones.isNotEmpty ? contact.phones.first : '');
    final subtitle = contact.name.isNotEmpty
        ? (contact.phones.isNotEmpty
              ? contact.phones.first
              : l10n.contactsNoNumber)
        : (contact.phones.length > 1 ? contact.phones[1] : '');
    final initial = title.isEmpty ? '?' : title.substring(0, 1);
    final tone = _contactTone(palette, title);
    final avatarBackground = Color.lerp(
      palette.surface,
      tone,
      palette.isDark ? 0.32 : 0.22,
    )!;
    final avatarForeground = palette.isDark
        ? Color.lerp(tone, Colors.white, 0.55)!
        : Color.lerp(tone, Colors.black, 0.36)!;
    return GlassSurface(
      borderRadius: 18,
      blur: 0,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            key: ValueKey('contact-row-${contact.id}'),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: avatarBackground,
                      shape: BoxShape.circle,
                      border: Border.all(color: tone.withValues(alpha: 0.34)),
                    ),
                    child: Text(
                      initial,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: avatarForeground,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w600,
                            letterSpacing: -0.2,
                            color: palette.text,
                          ),
                        ),
                        if (!expanded && subtitle.isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              color:
                                  contact.name.isNotEmpty &&
                                      contact.phones.isEmpty
                                  ? palette.mutedText
                                  : palette.textSecondary,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Icon(
                    picking
                        ? Icons.chevron_right
                        : expanded
                        ? Icons.expand_less
                        : Icons.expand_more,
                    size: 22,
                    color: palette.mutedText,
                  ),
                ],
              ),
            ),
          ),
          if (expanded) ...[
            Divider(
              height: 1,
              thickness: 1,
              indent: 14,
              endIndent: 14,
              color: palette.hairline,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (contact.phones.isEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: palette.field,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.phone_outlined,
                            size: 19,
                            color: palette.mutedText,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              l10n.contactsNoNumber,
                              style: TextStyle(
                                fontSize: 13.5,
                                color: palette.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    for (var i = 0; i < contact.phones.length; i++) ...[
                      if (i > 0) const SizedBox(height: 8),
                      _ContactPhoneRow(
                        phone: contact.phones[i],
                        index: i,
                        onCall: () => onCall(contact.phones[i]),
                        onMessage: () => onMessage(contact.phones[i]),
                      ),
                    ],
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          key: const ValueKey('contact-edit'),
                          onPressed: onEdit,
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          label: Text(l10n.contactEdit),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: palette.link,
                            backgroundColor: palette.tint,
                            side: BorderSide(
                              color: palette.outline.withValues(alpha: 0.9),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          key: const ValueKey('contact-delete'),
                          onPressed: onDelete,
                          icon: const Icon(Icons.delete_outline, size: 18),
                          label: Text(l10n.phoneSmsDelete),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: palette.danger,
                            backgroundColor: palette.dangerTint,
                            side: BorderSide(
                              color: palette.danger.withValues(alpha: 0.35),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 头像底色取自主题色，按名称稳定挑选，保证同一联系人颜色不变。
Color _contactTone(AppPalette palette, String label) {
  final tones = <Color>[
    palette.main,
    palette.accent,
    palette.link,
    Color.lerp(palette.main, palette.accent, 0.5)!,
    Color.lerp(palette.accent, palette.link, 0.5)!,
    Color.lerp(palette.main, palette.link, 0.5)!,
  ];
  return tones[label.hashCode.abs() % tones.length];
}

class _ContactPhoneRow extends StatelessWidget {
  const _ContactPhoneRow({
    required this.phone,
    required this.index,
    required this.onCall,
    required this.onMessage,
  });

  final String phone;
  final int index;
  final VoidCallback onCall;
  final VoidCallback onMessage;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = AppPalette.of(context);
    return Container(
      height: 48,
      padding: const EdgeInsets.fromLTRB(12, 0, 8, 0),
      decoration: BoxDecoration(
        color: palette.field.withValues(alpha: 0.68),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: palette.glassBorder),
      ),
      child: Row(
        children: [
          Icon(Icons.phone_outlined, size: 18, color: palette.accent),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              phone,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
                color: palette.text,
                letterSpacing: 0.3,
              ),
            ),
          ),
          _ContactRoundButton(
            key: ValueKey('contact-call-$index'),
            tooltip: l10n.contactCall,
            icon: Icons.call_outlined,
            onPressed: onCall,
          ),
          const SizedBox(width: 8),
          _ContactRoundButton(
            key: ValueKey('contact-sms-$index'),
            tooltip: l10n.contactMessage,
            icon: Icons.chat_bubble_outline,
            onPressed: onMessage,
          ),
        ],
      ),
    );
  }
}

class _ContactRoundButton extends StatelessWidget {
  const _ContactRoundButton({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Tooltip(
      message: tooltip,
      child: Material(
        color: palette.tint,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: SizedBox(
            width: 32,
            height: 32,
            child: Icon(icon, size: 17, color: palette.accent),
          ),
        ),
      ),
    );
  }
}

class _NoticeCard extends StatelessWidget {
  const _NoticeCard({
    required this.icon,
    required this.title,
    required this.body,
    required this.actionLabel,
    required this.actionKey,
    required this.onPressed,
  });

  final IconData icon;
  final String title;
  final String body;
  final String actionLabel;
  final Key actionKey;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return _CardSurface(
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
              key: actionKey,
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

class _CardSurface extends StatelessWidget {
  const _CardSurface({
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

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.icon, required this.message, this.action});

  final IconData icon;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: GlassSurface(
            borderRadius: 22,
            blur: 16,
            padding: const EdgeInsets.all(24),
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
                  message,
                  textAlign: TextAlign.center,
                  style: palette.hintStyle,
                ),
                if (action != null) ...[const SizedBox(height: 16), action!],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
