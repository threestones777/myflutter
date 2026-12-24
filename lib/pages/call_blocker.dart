import 'dart:async';

import 'package:flutter/services.dart';
import 'package:intaroado/l10n/app_localizations.dart';
import 'package:intaroado/services/call_blocker_service.dart';
import 'package:material_ui/material_ui.dart';

import '../services/app_theme.dart';
import '../widgets/app_toast.dart';
import '../widgets/glass.dart';

enum _BlockerMode { call, sms }

class CallBlockerPage extends StatefulWidget {
  const CallBlockerPage({super.key});

  @override
  State<CallBlockerPage> createState() => _CallBlockerPageState();
}

class _CallBlockerPageState extends State<CallBlockerPage>
    with WidgetsBindingObserver {
  static const _service = CallBlockerService();

  bool _loading = true;
  bool _loadError = false;
  bool _supported = CallBlockerService.isSupportedPlatform;
  bool _toggling = false;
  bool _refreshing = false;
  bool _catalogMissing = false;

  bool _enabled = false;
  bool _roleHeld = false;
  bool _smsDefault = false;
  _BlockerMode _mode = _BlockerMode.call;
  List<String> _prefixes = [];
  List<String> _exact = [];
  List<String> _whitelist = [];
  List<String> _keywords = [];
  Set<String> _citiesMobile = {};
  Set<String> _citiesLandline = {};
  List<BlockLogRecord> _log = [];
  List<CallBlockerCity> _cities = [];
  final Map<String, CallBlockerCity> _cityIndex = {};
  CallBlockerCatalog? _catalog;

  final TextEditingController _citySearch = TextEditingController();
  String _cityQuery = '';
  int _saveSequence = 0;

  @override
  void initState() {
    super.initState();
    if (CallBlockerService.isSupportedPlatform) {
      WidgetsBinding.instance.addObserver(this);
      _service.setEventHandler(_onNativeCall);
      unawaited(_load());
    }
  }

  @override
  void dispose() {
    if (CallBlockerService.isSupportedPlatform) {
      WidgetsBinding.instance.removeObserver(this);
      _service.setEventHandler(null);
    }
    _citySearch.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_toggling) {
      unawaited(_refreshFromNative());
    }
  }

  Future<void> _onNativeCall(MethodCall call) async {
    if (call.method == 'blockLogChanged' && mounted) {
      await _refreshFromNative();
    }
  }

  Future<void> _load() async {
    try {
      final state = await _service.getState();
      if (!mounted) return;
      _applyState(state, notify: false);
      setState(() => _loading = false);
      if (state.supported) unawaited(_loadCities());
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

  Future<void> _loadCities() async {
    try {
      final catalog = await _service.getCities();
      if (!mounted) return;
      setState(() {
        _catalog = catalog;
        _cities = catalog.cities;
        _cityIndex
          ..clear()
          ..addEntries(catalog.cities.map((city) => MapEntry(city.id, city)));
        _catalogMissing = catalog.cities.isEmpty;
      });
    } on PlatformException {
      if (mounted) setState(() => _catalogMissing = true);
    } on MissingPluginException {
      if (mounted) setState(() => _catalogMissing = true);
    } catch (_) {
      if (mounted) setState(() => _catalogMissing = true);
    }
  }

  Future<void> _refreshFromNative() async {
    if (_refreshing || !mounted) return;
    setState(() => _refreshing = true);
    try {
      final state = await _service.getState();
      if (mounted) _applyState(state);
    } on PlatformException {
      // Keep the last known state.
    } on MissingPluginException {
      // Keep the last known state.
    } catch (_) {
      // Keep the last known state.
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  void _applyState(CallBlockerState state, {bool notify = true}) {
    _supported = state.supported;
    _roleHeld = state.roleHeld;
    _smsDefault = state.smsDefault;
    _enabled = state.enabled;
    _prefixes = state.prefixes.toList()..sort();
    _exact = state.exactNumbers.toList()..sort();
    _whitelist = state.whitelist.toList()..sort();
    _keywords = state.keywords.toList();
    _citiesMobile = state.citiesMobile.toSet();
    _citiesLandline = state.citiesLandline.toSet();
    _log = List.of(state.blockLog);
    if (notify && mounted) setState(() {});
  }

  Future<bool> _requestRole() =>
      _service.requestRole().timeout(const Duration(minutes: 3));

  Future<void> _requestSmsRole() async {
    try {
      final granted = await _service.requestSmsRole().timeout(
        const Duration(minutes: 3),
      );
      if (!mounted) return;
      if (!granted) {
        _showSnack(AppLocalizations.of(context).callBlockerSmsRoleDenied);
      }
      await _refreshFromNative();
    } on TimeoutException {
      if (mounted) {
        _showSnack(AppLocalizations.of(context).callBlockerRoleFailed);
      }
    } on MissingPluginException {
      if (mounted) {
        _showSnack(AppLocalizations.of(context).callBlockerLoadFailed);
      }
    } on PlatformException catch (error) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      _showSnack(switch (error.code) {
        'role_unavailable' => l10n.callBlockerSmsRoleUnavailable,
        'permission_denied' => l10n.callBlockerSmsRoleDenied,
        'unsupported' => l10n.callBlockerAndroidOnly,
        _ => l10n.callBlockerRoleFailed,
      });
      await _refreshFromNative();
    } catch (_) {
      if (mounted) {
        _showSnack(AppLocalizations.of(context).callBlockerRoleFailed);
      }
    }
  }

  Future<void> _changeEnabled(bool value) async {
    if (_toggling) return;
    setState(() => _toggling = true);
    try {
      if (value && !_roleHeld) {
        final granted = await _requestRole();
        if (!granted) {
          if (mounted) {
            _showSnack(AppLocalizations.of(context).callBlockerRoleDenied);
          }
          await _refreshFromNative();
          return;
        }
      }
      final state = await _service.setEnabled(value);
      if (!mounted) return;
      setState(() => _applyState(state, notify: false));
    } on TimeoutException {
      if (mounted) {
        _showSnack(AppLocalizations.of(context).callBlockerRoleFailed);
      }
      await _refreshFromNative();
    } on MissingPluginException {
      if (mounted) {
        _showSnack(AppLocalizations.of(context).callBlockerLoadFailed);
      }
    } on PlatformException catch (error) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      final unavailable = error.code == 'role_unavailable';
      _showSnack(
        switch (error.code) {
          'role_required' => l10n.callBlockerRoleRevoked,
          'role_unavailable' => l10n.callBlockerRoleUnavailable,
          'unsupported' => l10n.callBlockerAndroidOnly,
          _ => l10n.callBlockerRoleFailed,
        },
        actionLabel: unavailable ? l10n.callBlockerSettings : null,
        onAction: unavailable ? () => unawaited(_openSettings()) : null,
      );
      await _refreshFromNative();
    } catch (_) {
      if (mounted) {
        _showSnack(AppLocalizations.of(context).callBlockerRoleFailed);
      }
    } finally {
      if (mounted) setState(() => _toggling = false);
    }
  }

  Future<void> _openSettings() async {
    try {
      await _service.openDefaultAppsSettings();
    } on PlatformException {
      if (mounted) {
        _showSnack(AppLocalizations.of(context).callBlockerSettings);
      }
    } on MissingPluginException {
      // Nothing else to open.
    }
  }

  Future<void> _persistRules() async {
    final sequence = ++_saveSequence;
    try {
      final state = await _service.saveRules(
        prefixes: _prefixes,
        exactNumbers: _exact,
        whitelist: _whitelist,
        citiesMobile: _citiesMobile,
        citiesLandline: _citiesLandline,
        keywords: _keywords,
      );
      if (!mounted || sequence != _saveSequence) return;
      setState(() => _applyState(state, notify: false));
    } on MissingPluginException {
      if (mounted) {
        _showSnack(AppLocalizations.of(context).callBlockerSaveFailed);
      }
    } on PlatformException {
      if (!mounted) return;
      _showSnack(AppLocalizations.of(context).callBlockerSaveFailed);
      await _refreshFromNative();
    } catch (_) {
      if (mounted) {
        _showSnack(AppLocalizations.of(context).callBlockerSaveFailed);
      }
    }
  }

  Future<bool> _confirm({
    required String title,
    required String message,
    required Key cancelKey,
    required Key confirmKey,
  }) async {
    final l10n = AppLocalizations.of(context);
    final palette = AppPalette.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: palette.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(
          title,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: palette.text,
          ),
        ),
        content: Text(message, style: TextStyle(color: palette.textSecondary)),
        actions: [
          TextButton(
            key: cancelKey,
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            key: confirmKey,
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(
              backgroundColor: palette.main,
              foregroundColor: palette.onMain,
            ),
            child: Text(l10n.confirm),
          ),
        ],
      ),
    );
    return confirmed == true && mounted;
  }

  Future<bool> _confirmRemoveRule(String value) {
    final l10n = AppLocalizations.of(context);
    return _confirm(
      title: l10n.callBlockerRemoveRuleTitle,
      message: l10n.callBlockerRemoveRuleConfirm(value),
      cancelKey: const ValueKey('blocker-remove-cancel'),
      confirmKey: const ValueKey('blocker-remove-confirm'),
    );
  }

  Future<void> _removeExact(String number) async {
    if (!await _confirmRemoveRule(number)) return;
    setState(() => _exact.remove(number));
    unawaited(_persistRules());
  }

  Future<void> _removePrefix(String prefix) async {
    if (!await _confirmRemoveRule(prefix)) return;
    setState(() => _prefixes.remove(prefix));
    unawaited(_persistRules());
  }

  Future<void> _removeWhitelist(String number) async {
    if (!await _confirmRemoveRule(number)) return;
    setState(() => _whitelist.remove(number));
    unawaited(_persistRules());
  }

  Future<void> _removeKeyword(String keyword) async {
    if (!await _confirmRemoveRule(keyword)) return;
    setState(() => _keywords.remove(keyword));
    unawaited(_persistRules());
  }

  Future<void> _removeCityRule(String id, {required bool mobile}) async {
    final l10n = AppLocalizations.of(context);
    final label =
        '${_cityName(id)} · ${mobile ? l10n.callBlockerCityMobile : l10n.callBlockerCityLandline}';
    if (!await _confirmRemoveRule(label)) return;
    _toggleCity(id, mobile: mobile, selected: false);
  }

  void _toggleCity(String id, {required bool mobile, required bool selected}) {
    setState(() {
      final target = mobile ? _citiesMobile : _citiesLandline;
      if (selected) {
        target.add(id);
      } else {
        target.remove(id);
      }
    });
    unawaited(_persistRules());
  }

  Future<void> _clearCityRules() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await _confirm(
      title: l10n.callBlockerCityClear,
      message: l10n.callBlockerCityClearConfirm,
      cancelKey: const ValueKey('blocker-city-clear-cancel'),
      confirmKey: const ValueKey('blocker-city-clear-confirm'),
    );
    if (!confirmed) return;
    setState(() {
      _citiesMobile.clear();
      _citiesLandline.clear();
    });
    unawaited(_persistRules());
  }

  Future<void> _addExactNumber() async {
    final l10n = AppLocalizations.of(context);
    final value = await showDialog<String>(
      context: context,
      builder: (dialogContext) => _NumberDialog(
        title: l10n.callBlockerAddNumber,
        hint: l10n.callBlockerNumberInputHint,
        invalidMessage: l10n.callBlockerNumberInvalid,
        parser: normalizePhoneNumber,
        validator: (number) {
          if (_exact.contains(number)) {
            return l10n.callBlockerNumberDuplicate;
          }
          return null;
        },
      ),
    );
    if (value == null || !mounted) return;
    setState(() {
      _exact
        ..add(value)
        ..sort();
    });
    unawaited(_persistRules());
  }

  Future<void> _addPrefix() async {
    final l10n = AppLocalizations.of(context);
    final value = await showDialog<String>(
      context: context,
      builder: (dialogContext) => _NumberDialog(
        title: l10n.callBlockerAddPrefix,
        hint: l10n.callBlockerPrefixInputHint,
        invalidMessage: l10n.callBlockerPrefixInvalid,
        parser: normalizePrefix,
        validator: (prefix) {
          if (_prefixes.contains(prefix)) {
            return l10n.callBlockerPrefixDuplicate;
          }
          return null;
        },
      ),
    );
    if (value == null || !mounted) return;
    setState(() {
      _prefixes
        ..add(value)
        ..sort();
    });
    unawaited(_persistRules());
  }

  Future<void> _addWhitelistNumber() async {
    final l10n = AppLocalizations.of(context);
    final value = await showDialog<String>(
      context: context,
      builder: (dialogContext) => _NumberDialog(
        title: l10n.callBlockerWhitelistAdd,
        hint: l10n.callBlockerNumberInputHint,
        invalidMessage: l10n.callBlockerNumberInvalid,
        parser: normalizePhoneNumber,
        validator: (number) {
          if (_whitelist.contains(number)) {
            return l10n.callBlockerNumberDuplicate;
          }
          return null;
        },
      ),
    );
    if (value == null || !mounted) return;
    setState(() {
      _whitelist
        ..add(value)
        ..sort();
    });
    unawaited(_persistRules());
  }

  Future<void> _addKeyword() async {
    final l10n = AppLocalizations.of(context);
    final value = await showDialog<String>(
      context: context,
      builder: (dialogContext) => _NumberDialog(
        title: l10n.callBlockerAddKeyword,
        hint: l10n.callBlockerKeywordInputHint,
        invalidMessage: l10n.callBlockerKeywordInvalid,
        parser: normalizeKeyword,
        keyboardType: TextInputType.text,
        validator: (keyword) {
          if (_keywords.contains(keyword)) {
            return l10n.callBlockerKeywordDuplicate;
          }
          return null;
        },
      ),
    );
    if (value == null || !mounted) return;
    setState(() => _keywords.add(value));
    unawaited(_persistRules());
  }

  Future<void> _clearLog() async {
    final l10n = AppLocalizations.of(context);
    final palette = AppPalette.of(context);
    final sms = _mode == _BlockerMode.sms;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: palette.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(
          l10n.callBlockerLogClear,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: palette.text,
          ),
        ),
        content: Text(
          sms
              ? l10n.callBlockerSmsLogClearConfirm
              : l10n.callBlockerLogClearConfirm,
          style: TextStyle(color: palette.textSecondary),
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
            child: Text(l10n.confirm),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      final state = await _service.clearBlockLog(type: sms ? 'sms' : 'call');
      if (!mounted) return;
      setState(() => _applyState(state, notify: false));
      _showSnack(l10n.callBlockerLogCleared);
    } on PlatformException {
      if (mounted) _showSnack(l10n.callBlockerSaveFailed);
    } on MissingPluginException {
      if (mounted) _showSnack(l10n.callBlockerLoadFailed);
    }
  }

  void _showSnack(
    String message, {
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    if (!mounted) return;
    AppToast.show(
      context,
      message,
      actionLabel: actionLabel,
      onAction: onAction,
    );
  }

  Widget _withBackButton(Widget child) {
    if (!Navigator.of(context).canPop()) return child;
    final palette = AppPalette.of(context);
    return Stack(
      children: [
        Positioned.fill(child: child),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Align(
              alignment: AlignmentDirectional.topStart,
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: palette.glassFill,
                  border: Border.all(color: palette.glassBorder),
                ),
                child: IconButton(
                  key: const ValueKey('blocker-back'),
                  tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: Icon(Icons.arrow_back, color: palette.text),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        fit: StackFit.expand,
        children: [
          GlassBackdrop(palette: palette),
          _buildBody(context),
        ],
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = AppPalette.of(context);
    if (!CallBlockerService.isSupportedPlatform) {
      return _withBackButton(
        _CenteredMessage(
          icon: Icons.phone_disabled_outlined,
          title: l10n.callBlocker,
          message: l10n.callBlockerAndroidOnly,
        ),
      );
    }
    if (_loading) {
      return _withBackButton(
        Center(child: CircularProgressIndicator(color: palette.accent)),
      );
    }
    if (_loadError) {
      return _withBackButton(
        _CenteredMessage(
          icon: Icons.cloud_off_outlined,
          title: l10n.callBlocker,
          message: l10n.callBlockerLoadFailed,
          action: FilledButton(
            onPressed: _retry,
            style: FilledButton.styleFrom(
              backgroundColor: palette.main,
              foregroundColor: palette.onMain,
            ),
            child: Text(l10n.callBlockerRetry),
          ),
        ),
      );
    }
    if (!_supported) {
      return _withBackButton(
        _CenteredMessage(
          icon: Icons.phone_disabled_outlined,
          title: l10n.callBlocker,
          message: l10n.callBlockerAndroidOnly,
        ),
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
      child: SafeArea(
        bottom: true,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: DefaultTabController(
              length: 4,
              child: Column(
                children: [
                  Transform.translate(
                    offset: Offset(0, -statusBar),
                    child: _buildHero(l10n, statusBar),
                  ),
                  Expanded(
                    child: Transform.translate(
                      offset: Offset(0, -statusBar),
                      child: TabBarView(
                        children: _mode == _BlockerMode.call
                            ? [
                                _buildNumbersTab(l10n),
                                _buildCitiesTab(l10n),
                                _buildWhitelistTab(l10n),
                                _buildLogTab(l10n),
                              ]
                            : [
                                _buildNumbersTab(l10n),
                                _buildKeywordsTab(l10n),
                                _buildWhitelistTab(l10n),
                                _buildLogTab(l10n),
                              ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHero(AppLocalizations l10n, double statusBar) {
    final palette = AppPalette.of(context);
    final revoked = _mode == _BlockerMode.call && _enabled && !_roleHeld;
    final canPop = Navigator.of(context).canPop();
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [palette.main, palette.heroEnd],
        ),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      padding: EdgeInsets.fromLTRB(18, statusBar + 8, 18, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (canPop) ...[
                IconButton(
                  key: const ValueKey('blocker-back'),
                  tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: Icon(Icons.arrow_back, color: palette.onMain),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 32,
                    minHeight: 32,
                  ),
                  visualDensity: VisualDensity.compact,
                ),
                const SizedBox(width: 4),
              ],
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _buildRoleChip(l10n),
                    IconButton(
                      key: const ValueKey('blocker-info-button'),
                      icon: Icon(
                        Icons.info_outline,
                        size: 17,
                        color: palette.onMain.withValues(alpha: 0.72),
                      ),
                      tooltip: l10n.callBlocker,
                      onPressed: () => _showHeroNotes(l10n),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 28,
                        minHeight: 28,
                      ),
                    ),
                    if (revoked)
                      TextButton(
                        onPressed: _toggling
                            ? null
                            : () => _changeEnabled(true),
                        style: TextButton.styleFrom(
                          foregroundColor: palette.onMain,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: Text(l10n.callBlockerReauthorize),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              if (_toggling)
                SizedBox(
                  width: 26,
                  height: 26,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.4,
                    color: palette.onMain,
                  ),
                )
              else
                Transform.scale(
                  scale: 1.12,
                  child: Switch(
                    key: const ValueKey('blocker-enabled-switch'),
                    value: _enabled,
                    activeTrackColor: palette.onMain,
                    activeThumbColor: palette.main,
                    inactiveTrackColor: palette.onMain.withValues(alpha: 0.24),
                    inactiveThumbColor: palette.onMain,
                    onChanged: _changeEnabled,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          _buildModeSwitch(l10n),
          const SizedBox(height: 10),
          _buildTabs(l10n),
        ],
      ),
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
              key: const ValueKey('blocker-mode-call'),
              icon: Icons.call_outlined,
              label: l10n.callBlockerModeCall,
              selected: _mode == _BlockerMode.call,
              onTap: () => setState(() => _mode = _BlockerMode.call),
            ),
          ),
          const SizedBox(width: 3),
          Expanded(
            child: _ModeOption(
              key: const ValueKey('blocker-mode-sms'),
              icon: Icons.sms_outlined,
              label: l10n.callBlockerModeSms,
              selected: _mode == _BlockerMode.sms,
              onTap: () => setState(() => _mode = _BlockerMode.sms),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRoleChip(AppLocalizations l10n) {
    final palette = AppPalette.of(context);
    final sms = _mode == _BlockerMode.sms;
    final held = sms ? _smsDefault : _roleHeld;
    final foreground = held ? palette.onMain : Colors.white;
    final label = held
        ? (sms ? l10n.callBlockerSmsRoleHeld : l10n.callBlockerRoleHeld)
        : (sms ? l10n.callBlockerSmsRoleMissing : l10n.callBlockerRoleMissing);
    final chip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: held
            ? palette.onMain.withValues(alpha: 0.14)
            : palette.solidDanger,
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            held ? Icons.verified_outlined : Icons.error_outline,
            size: 14,
            color: foreground,
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: foreground,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
    if (!held) return chip;
    return GestureDetector(
      key: const ValueKey('blocker-role-chip'),
      behavior: HitTestBehavior.opaque,
      onTap: () => _showRoleRevokeGuide(l10n, sms: sms),
      child: chip,
    );
  }

  void _showRoleRevokeGuide(AppLocalizations l10n, {required bool sms}) {
    final palette = AppPalette.of(context);
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: palette.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(
          l10n.callBlockerRoleRevokeTitle,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: palette.text,
          ),
        ),
        content: Text(
          sms
              ? l10n.callBlockerRoleRevokeBodySms
              : l10n.callBlockerRoleRevokeBodyCall,
          style: TextStyle(
            fontSize: 13.5,
            height: 1.5,
            color: palette.textSecondary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(l10n.close),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              unawaited(_openSettings());
            },
            style: FilledButton.styleFrom(
              backgroundColor: palette.main,
              foregroundColor: palette.onMain,
            ),
            child: Text(l10n.callBlockerSettings),
          ),
        ],
      ),
    );
  }

  void _showHeroNotes(AppLocalizations l10n) {
    final palette = AppPalette.of(context);
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: palette.surface,
        title: Text(l10n.callBlocker),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildDialogNote(
              Icons.shield_outlined,
              _enabled ? l10n.callBlockerPrivacy : l10n.callBlockerEnableHint,
            ),
            const SizedBox(height: 10),
            _buildDialogNote(Icons.schedule, l10n.callBlockerFailOpen),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(l10n.confirm),
          ),
        ],
      ),
    );
  }

  Widget _buildDialogNote(IconData icon, String text) {
    final palette = AppPalette.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 17, color: palette.accent),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: TextStyle(fontSize: 13, height: 1.4, color: palette.text),
          ),
        ),
      ],
    );
  }

  Widget _buildTabs(AppLocalizations l10n) {
    final palette = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: palette.onMain.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
      ),
      child: TabBar(
        isScrollable: false,
        dividerColor: Colors.transparent,
        indicatorSize: TabBarIndicatorSize.tab,
        indicator: BoxDecoration(
          color: palette.isDark
              ? palette.onMain.withValues(alpha: 0.22)
              : palette.onMain,
          borderRadius: BorderRadius.circular(13),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(
                alpha: palette.isDark ? 0.26 : 0.08,
              ),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        labelColor: palette.isDark ? palette.onMain : palette.main,
        unselectedLabelColor: palette.onMain.withValues(
          alpha: palette.isDark ? 0.62 : 0.82,
        ),
        labelStyle: const TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          height: 1.15,
        ),
        unselectedLabelStyle: const TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w500,
          height: 1.15,
        ),
        tabs: [
          _buildTab(Icons.dialpad_outlined, l10n.callBlockerNumbersTab),
          _mode == _BlockerMode.call
              ? _buildTab(Icons.location_city_outlined, l10n.callBlockerCities)
              : _buildTab(Icons.tag, l10n.callBlockerKeywordsTab),
          _buildTab(Icons.verified_user_outlined, l10n.callBlockerWhitelist),
          _buildTab(Icons.history, l10n.callBlockerLogTab),
        ],
      ),
    );
  }

  Widget _buildTab(IconData icon, String label) {
    return Tab(
      height: 42,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 17),
          const SizedBox(height: 2),
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }

  Widget _buildNumbersTab(AppLocalizations l10n) {
    final sms = _mode == _BlockerMode.sms;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        ..._smsRoleNotice(l10n),
        if (sms) ...[
          _InfoNote(
            icon: Icons.swap_vert,
            text: l10n.callBlockerSmsSharedRules,
          ),
          const SizedBox(height: 12),
        ],
        _SectionCard(
          icon: Icons.segment,
          title: l10n.callBlockerPrefixes,
          subtitle: l10n.callBlockerPrefixesHint,
          badge: _prefixes.length,
          trailing: _AddButton(
            tooltip: l10n.callBlockerAddPrefix,
            onPressed: _addPrefix,
          ),
          child: _prefixes.isEmpty
              ? _EmptyHint(
                  icon: Icons.segment,
                  text: l10n.callBlockerNoPrefixes,
                )
              : Column(
                  children: [
                    for (final prefix in _prefixes)
                      _NumberRow(
                        number: prefix,
                        icon: Icons.segment,
                        onDelete: () => _removePrefix(prefix),
                      ),
                  ],
                ),
        ),
        const SizedBox(height: 12),
        _SectionCard(
          icon: Icons.numbers,
          title: l10n.callBlockerExactNumbers,
          subtitle: l10n.callBlockerExactHint,
          badge: _exact.length,
          trailing: _AddButton(
            tooltip: l10n.callBlockerAddNumber,
            onPressed: _addExactNumber,
          ),
          child: _exact.isEmpty
              ? _EmptyHint(
                  icon: Icons.phone_outlined,
                  text: l10n.callBlockerNoNumbers,
                )
              : Column(
                  children: [
                    for (final number in _exact)
                      _NumberRow(
                        number: number,
                        onDelete: () => _removeExact(number),
                      ),
                  ],
                ),
        ),
        const SizedBox(height: 14),
        _InfoNote(
          icon: Icons.filter_alt_outlined,
          text: sms
              ? l10n.callBlockerSmsMatchOrder
              : l10n.callBlockerMatchOrder,
        ),
      ],
    );
  }

  List<Widget> _smsRoleNotice(AppLocalizations l10n) {
    if (_mode != _BlockerMode.sms || _smsDefault) return const [];
    final palette = AppPalette.of(context);
    return [
      _Surface(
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
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.sms_failed_outlined,
                    size: 18,
                    color: palette.accent,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    l10n.callBlockerSmsRoleMissing,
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
            Text(l10n.callBlockerSmsRoleBody, style: palette.hintStyle),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                onPressed: _requestSmsRole,
                style: FilledButton.styleFrom(
                  backgroundColor: palette.main,
                  foregroundColor: palette.onMain,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  l10n.callBlockerSmsRoleAction,
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
    ];
  }

  Widget _buildKeywordsTab(AppLocalizations l10n) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        ..._smsRoleNotice(l10n),
        _SectionCard(
          icon: Icons.tag,
          title: l10n.callBlockerKeywords,
          subtitle: l10n.callBlockerKeywordsHint,
          badge: _keywords.length,
          trailing: _AddButton(
            tooltip: l10n.callBlockerAddKeyword,
            onPressed: _addKeyword,
          ),
          child: _keywords.isEmpty
              ? _EmptyHint(
                  icon: Icons.shield_outlined,
                  text: l10n.callBlockerNoKeywords,
                )
              : Column(
                  children: [
                    for (final keyword in _keywords)
                      _NumberRow(
                        key: ValueKey('keyword-$keyword'),
                        number: keyword,
                        icon: Icons.tag,
                        onDelete: () => _removeKeyword(keyword),
                      ),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _buildCitiesTab(AppLocalizations l10n) {
    final palette = AppPalette.of(context);
    final query = _cityQuery.toLowerCase();
    final filtered = query.isEmpty
        ? _cities
        : _cities
              .where(
                (city) =>
                    city.city.toLowerCase().contains(query) ||
                    city.province.toLowerCase().contains(query) ||
                    city.areaCodes.any((code) => code.contains(query)),
              )
              .toList();
    final provinces = <String, List<CallBlockerCity>>{};
    for (final city in filtered) {
      provinces.putIfAbsent(city.province, () => []).add(city);
    }
    final selectedCount = _citiesMobile.length + _citiesLandline.length;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        _InfoNote(icon: Icons.info_outline, text: l10n.callBlockerCitiesHint),
        const SizedBox(height: 12),
        _Surface(
          radius: 16,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: TextField(
            controller: _citySearch,
            onChanged: (value) => setState(() => _cityQuery = value.trim()),
            textInputAction: TextInputAction.search,
            style: TextStyle(fontSize: 13.5, color: palette.text),
            decoration: InputDecoration(
              hintText: l10n.callBlockerCitySearch,
              hintStyle: TextStyle(fontSize: 13, color: palette.mutedText),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(vertical: 13),
              icon: Icon(Icons.search, size: 20, color: palette.mutedText),
              suffixIcon: _cityQuery.isEmpty
                  ? null
                  : IconButton(
                      onPressed: () {
                        _citySearch.clear();
                        setState(() => _cityQuery = '');
                      },
                      icon: const Icon(Icons.close, size: 18),
                      tooltip: MaterialLocalizations.of(context)
                          .clearButtonTooltip,
                      visualDensity: VisualDensity.compact,
                    ),
            ),
          ),
        ),
        if (selectedCount > 0) ...[
          const SizedBox(height: 12),
          _SectionCard(
            icon: Icons.check_circle_outline,
            title: l10n.callBlockerCitySelected,
            badge: selectedCount,
            trailing: TextButton(
              onPressed: _clearCityRules,
              style: TextButton.styleFrom(
                foregroundColor: palette.accent,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                l10n.callBlockerCityClear,
                style: const TextStyle(fontSize: 12),
              ),
            ),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final id in _orderedSelected(_citiesMobile))
                  _selectedCityChip(id, true, l10n),
                for (final id in _orderedSelected(_citiesLandline))
                  _selectedCityChip(id, false, l10n),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        if (_catalogMissing && _cities.isEmpty)
          _EmptyHint(
            icon: Icons.location_off_outlined,
            text: l10n.callBlockerCityDataMissing,
          )
        else if (query.isNotEmpty)
          _SectionCard(
            icon: Icons.location_city_outlined,
            title: l10n.callBlockerCities,
            child: filtered.isEmpty
                ? _EmptyHint(
                    icon: Icons.search_off_outlined,
                    text: l10n.callBlockerCityNoMatches,
                  )
                : Column(
                    children: [
                      for (final city in filtered) _cityRow(city, l10n),
                    ],
                  ),
          )
        else
          for (final entry in provinces.entries)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _Surface(
                radius: 18,
                child: ExpansionTile(
                  key: PageStorageKey<String>(
                    'call-blocker-province-${entry.key}',
                  ),
                  tilePadding: const EdgeInsets.symmetric(horizontal: 16),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  shape: const Border(),
                  collapsedShape: const Border(),
                  iconColor: palette.accent,
                  collapsedIconColor: palette.mutedText,
                  textColor: palette.text,
                  collapsedTextColor: palette.text,
                  title: Row(
                    children: [
                      Expanded(
                        child: Text(
                          entry.key,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (_provinceSelectedCount(entry.value) > 0) ...[
                        _CountBadge(count: _provinceSelectedCount(entry.value)),
                        const SizedBox(width: 4),
                      ],
                    ],
                  ),
                  children: [
                    for (final city in entry.value) _cityRow(city, l10n),
                  ],
                ),
              ),
            ),
        const SizedBox(height: 6),
        Text(
          l10n.callBlockerCityUnknown,
          textAlign: TextAlign.center,
          style: palette.hintStyle,
        ),
        if (_catalog != null && _catalog!.version.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              l10n.callBlockerDataCredit(
                _catalog!.source.isEmpty
                    ? 'EeeMt/phone-number-geo'
                    : _catalog!.source,
                _catalog!.version,
                _catalog!.license.isEmpty ? 'MIT' : _catalog!.license,
              ),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 10.5,
                color: palette.mutedText,
                height: 1.3,
              ),
            ),
          ),
      ],
    );
  }

  int _provinceSelectedCount(List<CallBlockerCity> cities) {
    var count = 0;
    for (final city in cities) {
      if (_citiesMobile.contains(city.id)) count++;
      if (_citiesLandline.contains(city.id)) count++;
    }
    return count;
  }

  Widget _cityRow(CallBlockerCity city, AppLocalizations l10n) {
    final palette = AppPalette.of(context);
    final mobile = _citiesMobile.contains(city.id);
    final landline = _citiesLandline.contains(city.id);
    final subtitle = [
      if (city.province != city.city) city.province,
      if (city.areaCodes.isNotEmpty) city.areaCodes.join(' / '),
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  city.city,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: palette.text,
                  ),
                ),
                if (subtitle.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      subtitle,
                      style: TextStyle(fontSize: 11, color: palette.mutedText),
                    ),
                  ),
              ],
            ),
          ),
          _CityToggle(
            mobileKey: ValueKey('city-${city.id}-mobile'),
            landlineKey: ValueKey('city-${city.id}-landline'),
            mobileLabel: l10n.callBlockerCityMobile,
            landlineLabel: l10n.callBlockerCityLandline,
            mobile: mobile,
            landline: landline,
            onMobile: () =>
                _toggleCity(city.id, mobile: true, selected: !mobile),
            onLandline: () =>
                _toggleCity(city.id, mobile: false, selected: !landline),
          ),
        ],
      ),
    );
  }

  Widget _selectedCityChip(String id, bool mobile, AppLocalizations l10n) {
    final palette = AppPalette.of(context);
    return InputChip(
      label: Text(
        '${_cityName(id)} · ${mobile ? l10n.callBlockerCityMobile : l10n.callBlockerCityLandline}',
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w500,
          color: palette.text,
        ),
      ),
      onDeleted: () => _removeCityRule(id, mobile: mobile),
      deleteIcon: Icon(Icons.close, size: 14, color: palette.textSecondary),
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      backgroundColor: palette.field,
      side: BorderSide(color: palette.outline.withValues(alpha: 0.35)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      padding: const EdgeInsets.symmetric(horizontal: 4),
    );
  }

  Iterable<String> _orderedSelected(Set<String> selected) sync* {
    final seen = <String>{};
    for (final city in _cities) {
      if (selected.contains(city.id) && seen.add(city.id)) yield city.id;
    }
    for (final id in selected) {
      if (seen.add(id)) yield id;
    }
  }

  String _cityName(String id) {
    final city = _cityIndex[id];
    if (city != null) return city.city;
    final parts = id.split('|');
    return parts.length > 1 && parts[1].isNotEmpty ? parts[1] : id;
  }

  Widget _buildWhitelistTab(AppLocalizations l10n) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        ..._smsRoleNotice(l10n),
        _SectionCard(
          icon: Icons.verified_user_outlined,
          title: l10n.callBlockerWhitelist,
          subtitle: l10n.callBlockerWhitelistHint,
          badge: _whitelist.length,
          trailing: _AddButton(
            tooltip: l10n.callBlockerWhitelistAdd,
            onPressed: _addWhitelistNumber,
          ),
          child: _whitelist.isEmpty
              ? _EmptyHint(
                  icon: Icons.person_add_alt_outlined,
                  text: l10n.callBlockerWhitelistEmpty,
                )
              : Column(
                  children: [
                    for (final number in _whitelist)
                      _NumberRow(
                        number: number,
                        onDelete: () => _removeWhitelist(number),
                      ),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _buildLogTab(AppLocalizations l10n) {
    final palette = AppPalette.of(context);
    final sms = _mode == _BlockerMode.sms;
    final records = sms
        ? _log.where((record) => record.type == 'sms').toList()
        : _log.where((record) => record.type != 'sms').toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        ..._smsRoleNotice(l10n),
        _SectionCard(
          icon: Icons.history,
          title: l10n.callBlockerLog,
          subtitle: sms && records.isNotEmpty
              ? l10n.callBlockerSmsContentHint
              : null,
          smallSubtitle: true,
          badge: records.length,
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                onPressed: _refreshing
                    ? null
                    : () => unawaited(_refreshFromNative()),
                icon: const Icon(Icons.refresh, size: 19),
                tooltip: l10n.callBlockerRefresh,
                style: IconButton.styleFrom(
                  foregroundColor: palette.textSecondary,
                  minimumSize: const Size(36, 36),
                  padding: EdgeInsets.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                onPressed: records.isEmpty ? null : _clearLog,
                icon: const Icon(Icons.delete_sweep_outlined, size: 19),
                tooltip: l10n.callBlockerLogClear,
                style: IconButton.styleFrom(
                  foregroundColor: palette.textSecondary,
                  minimumSize: const Size(36, 36),
                  padding: EdgeInsets.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ],
          ),
          child: records.isEmpty
              ? _EmptyHint(
                  icon: Icons.inbox_outlined,
                  text: sms
                      ? l10n.callBlockerSmsLogEmpty
                      : l10n.callBlockerLogEmpty,
                )
              : Column(
                  children: [
                    for (var index = 0; index < records.length; index++) ...[
                      if (index > 0)
                        Divider(height: 1, color: palette.hairline),
                      _logRow(records[index], l10n),
                    ],
                  ],
                ),
        ),
      ],
    );
  }

  Widget _logRow(BlockLogRecord record, AppLocalizations l10n) {
    final palette = AppPalette.of(context);
    final detail = _logDetail(record);
    final sms = record.type == 'sms';
    final hasName = record.name.isNotEmpty;
    final meta = [
      if (record.location.isNotEmpty) record.location,
      _formatTime(record.time),
      _ruleLabel(l10n, record.rule),
    ].where((part) => part.isNotEmpty).join(' · ');
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: palette.dangerTint,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(
              sms ? Icons.sms_failed_outlined : Icons.phone_disabled_outlined,
              size: 17,
              color: palette.danger,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hasName ? record.name : record.number,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: palette.text,
                    letterSpacing: 0.3,
                  ),
                ),
                if (hasName) ...[
                  const SizedBox(height: 1),
                  Text(
                    record.number,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: palette.mutedText,
                      letterSpacing: 0.2,
                    ),
                  ),
                ],
                const SizedBox(height: 3),
                Text(
                  meta,
                  style: TextStyle(fontSize: 11.5, color: palette.mutedText),
                ),
                if (detail.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      l10n.callBlockerLogDetail(detail),
                      style: TextStyle(
                        fontSize: 11.5,
                        color: palette.textSecondary,
                      ),
                    ),
                  ),
                if (sms && record.preview.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(
                      '“${record.preview}”',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: palette.mutedText,
                        height: 1.35,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
    if (!sms || record.preview.isEmpty) return row;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onLongPress: () => _showSmsContent(record, l10n),
      child: row,
    );
  }

  void _showSmsContent(BlockLogRecord record, AppLocalizations l10n) {
    final palette = AppPalette.of(context);
    final detail = _logDetail(record);
    final meta = [
      if (record.location.isNotEmpty) record.location,
      _formatTime(record.time),
      _ruleLabel(l10n, record.rule),
    ].where((part) => part.isNotEmpty).join(' · ');
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: palette.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(
          l10n.callBlockerSmsContentTitle,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: palette.text,
          ),
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 380),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  record.name.isNotEmpty
                      ? '${record.name} · ${record.number}'
                      : record.number,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: palette.mutedText,
                  ),
                ),
                if (meta.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    meta,
                    style: TextStyle(fontSize: 11.5, color: palette.mutedText),
                  ),
                ],
                if (detail.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    l10n.callBlockerLogDetail(detail),
                    style: TextStyle(
                      fontSize: 11.5,
                      color: palette.textSecondary,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Text(
                  record.preview,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.5,
                    color: palette.text,
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(l10n.close),
          ),
        ],
      ),
    );
  }

  String _ruleLabel(AppLocalizations l10n, String rule) {
    return switch (rule) {
      'exact' => l10n.callBlockerLogRuleExact,
      'segment17x' => l10n.callBlockerLogRuleSegment17x,
      'prefix400' => l10n.callBlockerLogRule400,
      'prefix' => l10n.callBlockerLogRulePrefix,
      'cityMobile' => l10n.callBlockerLogRuleCityMobile,
      'cityLandline' => l10n.callBlockerLogRuleCityLandline,
      'smsKeyword' => l10n.callBlockerLogRuleSmsKeyword,
      _ => rule,
    };
  }

  String _logDetail(BlockLogRecord record) {
    if (record.detail.isEmpty) return '';
    return switch (record.rule) {
      'exact' => '',
      'cityMobile' || 'cityLandline' => _cityName(record.detail),
      _ => record.detail,
    };
  }

  String _formatTime(int milliseconds) {
    if (milliseconds <= 0) return '';
    final date = DateTime.fromMillisecondsSinceEpoch(milliseconds);
    final material = MaterialLocalizations.of(context);
    final day = material.formatMediumDate(date);
    final time = material.formatTimeOfDay(TimeOfDay.fromDateTime(date));
    return '$day $time';
  }
}

class _Surface extends StatelessWidget {
  const _Surface({required this.child, this.radius = 20, this.padding});

  final Widget child;
  final double radius;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return GlassSurface(
      borderRadius: radius,
      padding: padding ?? EdgeInsets.zero,
      child: child,
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.icon,
    required this.title,
    this.subtitle,
    this.smallSubtitle = false,
    this.badge,
    this.trailing,
    required this.child,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final bool smallSubtitle;
  final int? badge;
  final Widget? trailing;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final count = badge ?? 0;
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
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 19, color: palette.accent),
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
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: palette.text,
                            ),
                          ),
                        ),
                        if (count > 0) ...[
                          const SizedBox(width: 8),
                          _CountBadge(count: count),
                        ],
                      ],
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        style: smallSubtitle
                            ? palette.hintStyle.copyWith(fontSize: 10.5)
                            : palette.hintStyle,
                      ),
                    ],
                  ],
                ),
              ),
              if (trailing != null) const SizedBox(width: 8),
              ?trailing,
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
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

class _AddButton extends StatelessWidget {
  const _AddButton({required this.tooltip, required this.onPressed});

  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return IconButton(
      onPressed: onPressed,
      tooltip: tooltip,
      icon: const Icon(Icons.add, size: 20),
      style: IconButton.styleFrom(
        backgroundColor: palette.tint,
        foregroundColor: palette.accent,
        minimumSize: const Size(36, 36),
        padding: EdgeInsets.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    );
  }
}

class _CityToggle extends StatelessWidget {
  const _CityToggle({
    required this.mobileKey,
    required this.landlineKey,
    required this.mobileLabel,
    required this.landlineLabel,
    required this.mobile,
    required this.landline,
    required this.onMobile,
    required this.onLandline,
  });

  final Key mobileKey;
  final Key landlineKey;
  final String mobileLabel;
  final String landlineLabel;
  final bool mobile;
  final bool landline;
  final VoidCallback onMobile;
  final VoidCallback onLandline;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: palette.field,
        borderRadius: BorderRadius.circular(11),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _ToggleSegment(
            key: mobileKey,
            label: mobileLabel,
            selected: mobile,
            onTap: onMobile,
          ),
          const SizedBox(width: 2),
          _ToggleSegment(
            key: landlineKey,
            label: landlineLabel,
            selected: landline,
            onTap: onLandline,
          ),
        ],
      ),
    );
  }
}

class _ToggleSegment extends StatelessWidget {
  const _ToggleSegment({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Material(
      color: selected ? palette.main : Colors.transparent,
      borderRadius: BorderRadius.circular(9),
      child: InkWell(
        borderRadius: BorderRadius.circular(9),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              color: selected ? palette.onMain : palette.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _InfoNote extends StatelessWidget {
  const _InfoNote({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: palette.tint.withValues(alpha: palette.isDark ? 0.72 : 0.80),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.glassBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 17, color: palette.accent),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: palette.hintStyle)),
        ],
      ),
    );
  }
}

class _EmptyHint extends StatelessWidget {
  const _EmptyHint({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return SizedBox(
      width: double.infinity,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 22),
        child: Column(
          children: [
            Icon(icon, size: 30, color: palette.mutedText),
            const SizedBox(height: 10),
            Text(text, textAlign: TextAlign.center, style: palette.hintStyle),
          ],
        ),
      ),
    );
  }
}

class _NumberRow extends StatelessWidget {
  const _NumberRow({
    super.key,
    required this.number,
    required this.onDelete,
    this.icon = Icons.phone_outlined,
  });

  final String number;
  final VoidCallback onDelete;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.fromLTRB(12, 5, 4, 5),
      decoration: BoxDecoration(
        color: palette.field,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: palette.outline.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 16, color: palette.textSecondary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              number,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: palette.text,
                letterSpacing: 0.4,
              ),
            ),
          ),
          IconButton(
            onPressed: onDelete,
            icon: const Icon(Icons.close, size: 16),
            tooltip: MaterialLocalizations.of(context).deleteButtonTooltip,
            style: IconButton.styleFrom(
              foregroundColor: palette.mutedText,
              minimumSize: const Size(34, 34),
              padding: EdgeInsets.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
        ],
      ),
    );
  }
}

class _NumberDialog extends StatefulWidget {
  const _NumberDialog({
    required this.title,
    required this.hint,
    required this.invalidMessage,
    required this.parser,
    required this.validator,
    this.keyboardType = TextInputType.phone,
  });

  final String title;
  final String hint;
  final String invalidMessage;
  final String? Function(String raw) parser;
  final String? Function(String number) validator;
  final TextInputType keyboardType;

  @override
  State<_NumberDialog> createState() => _NumberDialogState();
}

class _NumberDialogState extends State<_NumberDialog> {
  final TextEditingController _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final normalized = widget.parser(_controller.text);
    if (normalized == null) {
      setState(() => _error = widget.invalidMessage);
      return;
    }
    final error = widget.validator(normalized);
    if (error != null) {
      setState(() => _error = error);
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
        widget.title,
        style: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w700,
          color: palette.text,
        ),
      ),
      content: TextField(
        controller: _controller,
        autofocus: true,
        keyboardType: widget.keyboardType,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _submit(),
        onChanged: (_) {
          if (_error != null) setState(() => _error = null);
        },
        style: TextStyle(color: palette.text),
        decoration: InputDecoration(
          hintText: widget.hint,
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
      ),
    );
  }
}
