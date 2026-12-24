import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:intaroado/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../services/app_theme.dart';
import '../widgets/app_toast.dart';
import '../widgets/glass.dart';

class NetworkControlPage extends StatefulWidget {
  const NetworkControlPage({super.key});

  @override
  State<NetworkControlPage> createState() => _NetworkControlPageState();
}

class _NetworkControlPageState extends State<NetworkControlPage>
    with WidgetsBindingObserver {
  static const _channel = MethodChannel('intaroado/network_control');

  static bool get _supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  List<_InstalledApp> _apps = const [];
  Set<String> _blockedWifi = {};
  Set<String> _blockedMobile = {};
  Set<String> _appliedWifi = {};
  Set<String> _appliedMobile = {};
  bool _lockdown = false;
  bool _loading = true;
  bool _loadFailed = false;
  bool _applying = false;
  bool _systemTab = false;
  bool _searching = false;
  _NetworkFilter _filter = _NetworkFilter.all;
  _InstalledApp? _detailApp;
  final Map<String, bool> _backgroundData = <String, bool>{};
  final Map<String, bool> _roamingData = <String, bool>{};
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (_supported) {
      WidgetsBinding.instance.addObserver(this);
      _channel.setMethodCallHandler(_onNativeCall);
      unawaited(_load());
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    if (_supported) {
      WidgetsBinding.instance.removeObserver(this);
      _channel.setMethodCallHandler(null);
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_applying) _refresh();
  }

  static Set<String> _stringSet(Object? value) =>
      value is List ? value.whereType<String>().toSet() : <String>{};

  static List<_InstalledApp> _parseApps(List<Object?> raw) {
    final apps = <_InstalledApp>[];
    for (final item in raw) {
      if (item is! Map) continue;
      final package = item['package'];
      if (package is! String || package.isEmpty) continue;
      apps.add(
        _InstalledApp(
          package: package,
          label: item['label'] is String ? item['label'] as String : package,
          system: item['system'] == true,
          icon: item['icon'] is Uint8List ? item['icon'] as Uint8List : null,
        ),
      );
    }
    return apps;
  }

  void _applyStatus(Map<Object?, Object?> map) {
    _blockedWifi = _stringSet(map['wifi']);
    _blockedMobile = _stringSet(map['mobile']);
    _appliedWifi = _stringSet(map['appliedWifi']);
    _appliedMobile = _stringSet(map['appliedMobile']);
    _lockdown = map['lockdown'] == true;
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _loadFailed = false;
      });
    }
    try {
      final apps = await _channel.invokeListMethod<Object?>('getApps');
      final status = await _channel.invokeMapMethod<Object?, Object?>(
        'getStatus',
      );
      if (!mounted) return;
      setState(() {
        _apps = _parseApps(apps ?? const []);
        if (status != null) _applyStatus(status);
        _loading = false;
        _loadFailed = status == null;
      });
    } on PlatformException {
      if (mounted) setState(() => _loadFailed = true);
    } on MissingPluginException {
      if (mounted) setState(() => _loadFailed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _reloadApps() async {
    try {
      final apps = await _channel.invokeListMethod<Object?>('getApps');
      if (!mounted || apps == null) return;
      setState(() => _apps = _parseApps(apps));
    } on PlatformException {
      // Keep the current list; the next refresh will try again.
    } on MissingPluginException {
      // Keep the current list; the next refresh will try again.
    }
  }

  Future<void> _onNativeCall(MethodCall call) async {
    if (call.method == 'statusChanged' && call.arguments is Map && mounted) {
      final status = Map<Object?, Object?>.from(call.arguments as Map);
      final installed = _stringSet(status['installed']);
      setState(() => _applyStatus(status));
      final loaded = _apps.map((app) => app.package).toSet();
      if (!setEquals(installed, loaded)) unawaited(_reloadApps());
    }
  }

  Future<void> _refresh() async {
    try {
      final data = await _channel.invokeMapMethod<Object?, Object?>(
        'getStatus',
      );
      if (mounted && data != null) setState(() => _applyStatus(data));
    } on PlatformException {
      // A previously confirmed status is still useful when refresh fails.
    } on MissingPluginException {
      // A previously confirmed status is still useful when refresh fails.
    }
  }

  Future<void> _apply(Set<String> wifi, Set<String> mobile) async {
    if (_applying) return;
    setState(() => _applying = true);
    try {
      final data = await _channel.invokeMapMethod<Object?, Object?>(
        'setRules',
        {'blockedWifi': wifi.toList(), 'blockedMobile': mobile.toList()},
      );
      if (mounted && data != null) setState(() => _applyStatus(data));
    } on PlatformException catch (error) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      _showError(
        error.code == 'permission_denied'
            ? l10n.networkPermissionDenied
            : l10n.networkApplyFailed,
      );
    } on MissingPluginException {
      if (mounted) _showError(AppLocalizations.of(context).networkApplyFailed);
    } finally {
      if (mounted) setState(() => _applying = false);
    }
  }

  Future<void> _openSettings() async {
    try {
      await _channel.invokeMethod<void>('openVpnSettings');
    } on PlatformException {
      if (mounted) _showError(AppLocalizations.of(context).networkApplyFailed);
    } on MissingPluginException {
      if (mounted) _showError(AppLocalizations.of(context).networkApplyFailed);
    }
  }

  void _showError(String message) {
    AppToast.show(context, message);
  }

  void _toggle(String package, {required bool wifi}) {
    final next = {...(wifi ? _blockedWifi : _blockedMobile)};
    if (!next.remove(package)) next.add(package);
    if (wifi) {
      unawaited(_apply(next, _blockedMobile));
    } else {
      unawaited(_apply(_blockedWifi, next));
    }
  }

  void _toggleAll(List<_InstalledApp> apps, {required bool wifi}) {
    if (apps.isEmpty) return;
    final blocked = wifi ? _blockedWifi : _blockedMobile;
    final allAllowed = apps.every((app) => !blocked.contains(app.package));
    final next = {...blocked};
    for (final app in apps) {
      if (allAllowed) {
        next.add(app.package);
      } else {
        next.remove(app.package);
      }
    }
    if (wifi) {
      unawaited(_apply(next, _blockedMobile));
    } else {
      unawaited(_apply(_blockedWifi, next));
    }
  }

  List<_InstalledApp> get _tabApps =>
      _apps.where((app) => app.system == _systemTab).toList(growable: false);

  List<_InstalledApp> get _visibleApps {
    final query = _searchController.text.trim().toLowerCase();
    return _tabApps
        .where((app) {
          if (query.isNotEmpty &&
              !app.label.toLowerCase().contains(query) &&
              !app.package.toLowerCase().contains(query)) {
            return false;
          }
          if (_filter == _NetworkFilter.data &&
              !_blockedMobile.contains(app.package)) {
            return false;
          }
          if (_filter == _NetworkFilter.wifi &&
              !_blockedWifi.contains(app.package)) {
            return false;
          }
          return true;
        })
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final canPop = Navigator.of(context).canPop();
    final onBackground = palette.backdropIconBrightness;
    final onMain = palette.onMain.computeLuminance() > 0.45
        ? Brightness.dark
        : Brightness.light;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarIconBrightness: onBackground,
        statusBarBrightness: onBackground == Brightness.dark
            ? Brightness.light
            : Brightness.dark,
        systemNavigationBarIconBrightness: onMain,
      ),
      child: Scaffold(
        key: const ValueKey('network-page'),
        backgroundColor: Colors.transparent,
        body: Stack(
          fit: StackFit.expand,
          children: [
            GlassBackdrop(palette: palette),
            SafeArea(
              child: Stack(
                children: [
                  Column(
                    children: [
                      _buildHeader(context, palette, canPop),
                      Expanded(child: _buildContent(palette)),
                    ],
                  ),
                  if (_detailApp != null)
                    _buildDetailSheet(context, palette, _detailApp!),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, AppPalette palette, bool canPop) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
      child: Row(
        children: [
          if (canPop)
            IconButton(
              key: const ValueKey('network-back'),
              tooltip: MaterialLocalizations.of(context).backButtonTooltip,
              onPressed: () => Navigator.of(context).maybePop(),
              icon: Icon(Icons.arrow_back, color: palette.onBackdrop),
            ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                AppLocalizations.of(context).networkControl,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: palette.onBackdrop,
                ),
              ),
            ),
          ),
          IconButton(
            key: const ValueKey('network-search'),
            tooltip: AppLocalizations.of(context).networkSearch,
            onPressed: () {
              setState(() {
                _searching = !_searching;
                if (!_searching) _searchController.clear();
              });
            },
            icon: Icon(Icons.search, color: palette.onBackdrop),
          ),
          const SizedBox(width: 4),
        ],
      ),
    );
  }

  Widget _buildContent(AppPalette palette) {
    if (!_supported) {
      return Center(
        child: Text(
          AppLocalizations.of(context).networkAndroidOnly,
          style: TextStyle(color: palette.onBackdrop.withValues(alpha: 0.85)),
        ),
      );
    }
    if (_loading) {
      return Center(
        child: CircularProgressIndicator(color: palette.onBackdrop),
      );
    }
    if (_loadFailed) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              AppLocalizations.of(context).networkLoadFailed,
              style: TextStyle(
                color: palette.onBackdrop.withValues(alpha: 0.85),
              ),
            ),
            TextButton(
              onPressed: _load,
              style: TextButton.styleFrom(foregroundColor: palette.onBackdrop),
              child: Text(AppLocalizations.of(context).networkRetry),
            ),
          ],
        ),
      );
    }

    final l10n = AppLocalizations.of(context);
    final tabApps = _tabApps;
    final visible = _visibleApps;
    final canChange = !_applying && !_lockdown;
    final interrupted =
        !setEquals(_blockedWifi, _appliedWifi) ||
        !setEquals(_blockedMobile, _appliedMobile);
    final restricted = tabApps
        .where(
          (app) =>
              _blockedWifi.contains(app.package) ||
              _blockedMobile.contains(app.package),
        )
        .length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_searching)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: TextField(
              key: const ValueKey('network-search-field'),
              controller: _searchController,
              autofocus: true,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                isDense: true,
                filled: true,
                fillColor: palette.glassFill,
                prefixIcon: Icon(
                  Icons.search,
                  size: 18,
                  color: palette.mutedText,
                ),
                hintText: l10n.networkSearchHint,
                hintStyle: TextStyle(color: palette.mutedText),
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: palette.glassBorder),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: palette.glassBorder),
                ),
              ),
              style: TextStyle(fontSize: 14, color: palette.text),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 16, 10),
          child: Text(
            l10n.networkAppsCount(tabApps.length, restricted),
            style: TextStyle(
              fontSize: 12,
              color: palette.onBackdrop.withValues(alpha: 0.88),
            ),
          ),
        ),
        _buildTabs(l10n, palette),
        _buildFilters(l10n, palette, tabApps),
        SizedBox(
          height: 2,
          child: _applying
              ? LinearProgressIndicator(color: palette.accent)
              : null,
        ),
        if (_lockdown)
          _buildNotice(l10n.networkLockdown, palette, null)
        else if (interrupted)
          _buildNotice(l10n.networkInterrupted, palette, l10n.networkRestore),
        Expanded(
          child: visible.isEmpty
              ? _buildEmpty(l10n, palette)
              : _buildList(l10n, palette, visible, canChange),
        ),
      ],
    );
  }

  Widget _buildTabs(AppLocalizations l10n, AppPalette palette) {
    Widget tab(String label, bool selected, VoidCallback onTap, Key key) {
      return InkWell(
        key: key,
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 8),
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  color: selected
                      ? palette.onBackdrop
                      : palette.onBackdrop.withValues(alpha: 0.68),
                ),
              ),
            ),
            Container(
              height: 2.5,
              width: 24,
              decoration: BoxDecoration(
                color: selected ? palette.onBackdrop : Colors.transparent,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 0),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: palette.onBackdrop.withValues(alpha: 0.22),
            width: 1,
          ),
        ),
      ),
      child: Row(
        children: [
          tab(
            l10n.networkUserApps,
            !_systemTab,
            () => setState(() {
              _systemTab = false;
              _filter = _NetworkFilter.all;
            }),
            const ValueKey('network-tab-user'),
          ),
          const SizedBox(width: 22),
          tab(
            l10n.networkSystemApps,
            _systemTab,
            () => setState(() {
              _systemTab = true;
              _filter = _NetworkFilter.all;
            }),
            const ValueKey('network-tab-system'),
          ),
        ],
      ),
    );
  }

  Widget _buildFilters(
    AppLocalizations l10n,
    AppPalette palette,
    List<_InstalledApp> apps,
  ) {
    final unselectedBackground = palette.glassFill;

    Widget chip(String label, int count, _NetworkFilter filter, Key key) {
      final selected = _filter == filter;
      return InkWell(
        key: key,
        onTap: () => setState(() => _filter = filter),
        borderRadius: BorderRadius.circular(15),
        child: Container(
          height: 30,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: selected ? palette.main : unselectedBackground,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(
              color: selected ? palette.main : palette.glassBorder,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: selected ? palette.onMain : palette.textSecondary,
                ),
              ),
              const SizedBox(width: 5),
              Text(
                '$count',
                style: TextStyle(
                  fontSize: 12,
                  color: selected
                      ? palette.onMain.withValues(alpha: 0.8)
                      : palette.mutedText,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
      child: Row(
        children: [
          chip(
            l10n.networkAll,
            apps.length,
            _NetworkFilter.all,
            const ValueKey('network-filter-all'),
          ),
          const SizedBox(width: 8),
          chip(
            l10n.networkFilterData,
            apps.where((app) => _blockedMobile.contains(app.package)).length,
            _NetworkFilter.data,
            const ValueKey('network-filter-data'),
          ),
          const SizedBox(width: 8),
          chip(
            l10n.networkFilterWifi,
            apps.where((app) => _blockedWifi.contains(app.package)).length,
            _NetworkFilter.wifi,
            const ValueKey('network-filter-wifi'),
          ),
        ],
      ),
    );
  }

  Widget _buildEmpty(AppLocalizations l10n, AppPalette palette) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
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
                  width: 88,
                  height: 88,
                  decoration: BoxDecoration(
                    color: palette.tint,
                    borderRadius: BorderRadius.circular(28),
                  ),
                  child: Icon(
                    Icons.search_off_rounded,
                    size: 44,
                    color: palette.mutedText,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  l10n.networkEmptyTitle,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: palette.textSecondary,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  l10n.networkEmptyHint,
                  style: TextStyle(fontSize: 12, color: palette.mutedText),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNotice(String message, AppPalette palette, String? actionLabel) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
        decoration: BoxDecoration(
          color: palette.dangerTint,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                message,
                style: TextStyle(fontSize: 13, color: palette.text),
              ),
            ),
            if (actionLabel != null)
              TextButton(
                onPressed: _applying || _lockdown
                    ? null
                    : () => _apply(_blockedWifi, _blockedMobile),
                style: TextButton.styleFrom(
                  foregroundColor: palette.danger,
                  visualDensity: VisualDensity.compact,
                ),
                child: Text(actionLabel),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildList(
    AppLocalizations l10n,
    AppPalette palette,
    List<_InstalledApp> visible,
    bool canChange,
  ) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 20),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 4, 6, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  l10n.networkAll,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: palette.onBackdrop.withValues(alpha: 0.88),
                  ),
                ),
              ),
              _ColumnToggle(
                circleKey: const ValueKey('network-all-data'),
                label: l10n.networkData,
                state: _allState(visible, _blockedMobile),
                palette: palette,
                semanticLabel: '${l10n.networkAll} ${l10n.networkData}',
                onTap: canChange && visible.isNotEmpty
                    ? () => _toggleAll(visible, wifi: false)
                    : null,
              ),
              _ColumnToggle(
                circleKey: const ValueKey('network-all-wifi'),
                label: l10n.networkWifi,
                state: _allState(visible, _blockedWifi),
                palette: palette,
                semanticLabel: '${l10n.networkAll} ${l10n.networkWifi}',
                onTap: canChange && visible.isNotEmpty
                    ? () => _toggleAll(visible, wifi: true)
                    : null,
              ),
            ],
          ),
        ),
        GlassSurface(
          borderRadius: 16,
          child: Column(
            children: [
              for (final app in visible)
                _AppRow(
                  app: app,
                  wifiBlocked: _blockedWifi.contains(app.package),
                  mobileBlocked: _blockedMobile.contains(app.package),
                  palette: palette,
                  dataLabel: l10n.networkData,
                  wifiLabel: l10n.networkWifi,
                  allowLabel: l10n.networkAllow,
                  blockLabel: l10n.networkBlock,
                  canChange: canChange,
                  canOpenDetail: !_searching,
                  onOpen: () => _openDetail(app),
                  onData: canChange
                      ? () => _toggle(app.package, wifi: false)
                      : null,
                  onWifi: canChange
                      ? () => _toggle(app.package, wifi: true)
                      : null,
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 12, 6, 0),
          child: Text(
            l10n.networkHint,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11.5,
              color: palette.onBackdrop.withValues(alpha: 0.82),
            ),
          ),
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: TextButton.icon(
              onPressed: _openSettings,
              style: TextButton.styleFrom(foregroundColor: palette.onBackdrop),
              icon: const Icon(Icons.settings_outlined),
              label: Text(l10n.networkSettings),
            ),
          ),
        ),
      ],
    );
  }

  void _openDetail(_InstalledApp app) {
    setState(() => _detailApp = app);
  }

  Future<void> _closeDetail() async {
    if (_detailApp == null) return;
    setState(() => _detailApp = null);
  }

  void _resetDetail(AppPalette palette) {
    final app = _detailApp;
    if (app == null) return;
    final wifi = _blockedWifi;
    final mobile = _blockedMobile;
    if (!wifi.contains(app.package) && !mobile.contains(app.package)) return;
    final nextWifi = {...wifi}..remove(app.package);
    final nextMobile = {...mobile}..remove(app.package);
    setState(() {
      _backgroundData.remove(app.package);
      _roamingData.remove(app.package);
    });
    unawaited(_apply(nextWifi, nextMobile));
    _showError(AppLocalizations.of(context).networkRestoredDefaults);
  }

  bool _backgroundDataFor(_InstalledApp app) =>
      _backgroundData.putIfAbsent(app.package, () => false);

  bool _roamingDataFor(_InstalledApp app) =>
      _roamingData.putIfAbsent(app.package, () => false);

  void _toggleExtra(_InstalledApp app, String kind) {
    final values = kind == 'background' ? _backgroundData : _roamingData;
    values[app.package] = !(values[app.package] ?? false);
    setState(() {});
  }

  Widget _buildDetailSheet(
    BuildContext context,
    AppPalette palette,
    _InstalledApp app,
  ) {
    final l10n = AppLocalizations.of(context);
    final mobileBlocked = _blockedMobile.contains(app.package);
    final wifiBlocked = _blockedWifi.contains(app.package);
    final canChange = !_applying && !_lockdown;
    final backgroundData = _backgroundDataFor(app);
    final roamingData = _roamingDataFor(app);
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            key: const ValueKey('network-detail-scrim'),
            behavior: HitTestBehavior.opaque,
            onTap: _closeDetail,
            child: Container(color: const Color(0x660C1016)),
          ),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: Container(
            key: const ValueKey('network-detail-sheet'),
            width: double.infinity,
            decoration: const BoxDecoration(
              borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
            ),
            clipBehavior: Clip.antiAlias,
            child: BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: 24, sigmaY: 24),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color.lerp(
                        palette.surface,
                        Colors.white,
                        palette.isDark ? 0.08 : 0.35,
                      )!.withValues(alpha: palette.isDark ? 0.82 : 0.88),
                      palette.surface.withValues(
                        alpha: palette.isDark ? 0.86 : 0.90,
                      ),
                    ],
                  ),
                  border: Border(top: BorderSide(color: palette.glassBorder)),
                ),
                child: Material(
                  type: MaterialType.transparency,
                  child: SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(18, 8, 18, 20),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Center(
                            child: Container(
                              width: 40,
                              height: 4,
                              decoration: BoxDecoration(
                                color: palette.outline,
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              _AppAvatar(app: app, palette: palette, size: 46),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      app.label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w700,
                                        color: palette.text,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      app.package,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: palette.mutedText,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          _DetailSwitch(
                            key: const ValueKey('network-detail-data'),
                            icon: Icons.phonelink_off_rounded,
                            title: l10n.networkMobileData,
                            subtitle: l10n.networkMobileDataHint,
                            checked: !mobileBlocked,
                            enabled: canChange,
                            palette: palette,
                            onChanged: canChange
                                ? () => _toggle(app.package, wifi: false)
                                : null,
                          ),
                          _DetailSwitch(
                            key: const ValueKey('network-detail-wifi'),
                            icon: Icons.wifi,
                            title: l10n.networkWifi,
                            subtitle: l10n.networkWifiHint,
                            checked: !wifiBlocked,
                            enabled: canChange,
                            palette: palette,
                            onChanged: canChange
                                ? () => _toggle(app.package, wifi: true)
                                : null,
                          ),
                          _DetailSwitch(
                            key: const ValueKey('network-detail-background'),
                            icon: Icons.notifications_none_rounded,
                            title: l10n.networkBackgroundData,
                            subtitle: l10n.networkBackgroundDataHint,
                            checked: backgroundData,
                            enabled: canChange,
                            palette: palette,
                            onChanged: canChange
                                ? () => _toggleExtra(app, 'background')
                                : null,
                          ),
                          _DetailSwitch(
                            key: const ValueKey('network-detail-roaming'),
                            icon: Icons.public,
                            title: l10n.networkRoamingData,
                            subtitle: l10n.networkRoamingDataHint,
                            checked: roamingData,
                            enabled: canChange,
                            palette: palette,
                            onChanged: canChange
                                ? () => _toggleExtra(app, 'roaming')
                                : null,
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  l10n.networkControl,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: palette.textSecondary,
                                  ),
                                ),
                              ),
                              TextButton(
                                key: const ValueKey('network-detail-reset'),
                                onPressed: canChange
                                    ? () => _resetDetail(palette)
                                    : null,
                                style: TextButton.styleFrom(
                                  foregroundColor: palette.accent,
                                ),
                                child: Text(l10n.networkRestoreDefaults),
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
          ),
        ),
      ],
    );
  }

  static _CheckState _allState(List<_InstalledApp> apps, Set<String> blocked) {
    if (apps.isEmpty) return _CheckState.allowed;
    final count = apps.where((app) => blocked.contains(app.package)).length;
    if (count == 0) return _CheckState.allowed;
    if (count == apps.length) return _CheckState.blocked;
    return _CheckState.mixed;
  }
}

enum _NetworkFilter { all, data, wifi }

class _InstalledApp {
  const _InstalledApp({
    required this.package,
    required this.label,
    required this.system,
    required this.icon,
  });

  final String package;
  final String label;
  final bool system;
  final Uint8List? icon;
}

enum _CheckState { allowed, mixed, blocked }

class _ColumnToggle extends StatelessWidget {
  const _ColumnToggle({
    required this.circleKey,
    required this.label,
    required this.state,
    required this.palette,
    required this.semanticLabel,
    required this.onTap,
  });

  final Key circleKey;
  final String label;
  final _CheckState state;
  final AppPalette palette;
  final String semanticLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 62,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _CheckCircle(
            key: circleKey,
            state: state,
            palette: palette,
            onTap: onTap,
            semanticLabel: semanticLabel,
          ),
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: palette.onBackdrop.withValues(alpha: 0.88),
            ),
          ),
        ],
      ),
    );
  }
}

class _AppAvatar extends StatelessWidget {
  const _AppAvatar({
    required this.app,
    required this.palette,
    required this.size,
  });

  final _InstalledApp app;
  final AppPalette palette;
  final double size;

  @override
  Widget build(BuildContext context) {
    final icon = app.icon;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: palette.field,
        borderRadius: BorderRadius.circular(size * 0.28),
      ),
      clipBehavior: Clip.antiAlias,
      child: icon != null
          ? Image.memory(
              icon,
              width: size,
              height: size,
              fit: BoxFit.cover,
              gaplessPlayback: true,
            )
          : Center(
              child: Icon(
                Icons.apps_rounded,
                size: size * 0.5,
                color: palette.mutedText,
              ),
            ),
    );
  }
}

class _AppRow extends StatelessWidget {
  const _AppRow({
    required this.app,
    required this.wifiBlocked,
    required this.mobileBlocked,
    required this.palette,
    required this.dataLabel,
    required this.wifiLabel,
    required this.allowLabel,
    required this.blockLabel,
    required this.canChange,
    required this.canOpenDetail,
    required this.onOpen,
    required this.onData,
    required this.onWifi,
  });

  final _InstalledApp app;
  final bool wifiBlocked;
  final bool mobileBlocked;
  final AppPalette palette;
  final String dataLabel;
  final String wifiLabel;
  final String allowLabel;
  final String blockLabel;
  final bool canChange;
  final bool canOpenDetail;
  final VoidCallback onOpen;
  final VoidCallback? onData;
  final VoidCallback? onWifi;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        InkWell(
          key: ValueKey('network-app-${app.package}'),
          onTap: canOpenDetail ? onOpen : null,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
            child: Row(
              children: [
                _AppAvatar(app: app, palette: palette, size: 40),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    app.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: palette.text,
                    ),
                  ),
                ),
                _CheckCircle(
                  key: ValueKey('network-data-${app.package}'),
                  state: mobileBlocked
                      ? _CheckState.blocked
                      : _CheckState.allowed,
                  palette: palette,
                  onTap: onData,
                  semanticLabel:
                      '${app.label} $dataLabel ${mobileBlocked ? blockLabel : allowLabel}',
                ),
                _CheckCircle(
                  key: ValueKey('network-wifi-${app.package}'),
                  state: wifiBlocked
                      ? _CheckState.blocked
                      : _CheckState.allowed,
                  palette: palette,
                  onTap: onWifi,
                  semanticLabel:
                      '${app.label} $wifiLabel ${wifiBlocked ? blockLabel : allowLabel}',
                ),
              ],
            ),
          ),
        ),
        if (canChange && canOpenDetail)
          Padding(
            padding: const EdgeInsets.only(left: 66, right: 14),
            child: Divider(
              height: 0.5,
              thickness: 0.5,
              color: palette.hairline,
            ),
          ),
      ],
    );
  }
}

class _CheckCircle extends StatelessWidget {
  const _CheckCircle({
    super.key,
    required this.state,
    required this.palette,
    required this.onTap,
    required this.semanticLabel,
  });

  final _CheckState state;
  final AppPalette palette;
  final VoidCallback? onTap;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final Widget visual;
    switch (state) {
      case _CheckState.allowed:
        final checkColor = palette.main.computeLuminance() > 0.45
            ? const Color(0xFF17301D)
            : Colors.white;
        visual = Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: enabled
                ? palette.main
                : Color.lerp(palette.bg, palette.main, 0.35),
            shape: BoxShape.circle,
          ),
          child: Icon(Icons.check, size: 19, color: checkColor),
        );
      case _CheckState.mixed:
        visual = Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: palette.outline, width: 1.6),
          ),
          child: Icon(
            Icons.remove,
            size: 18,
            color: enabled ? palette.textSecondary : palette.mutedText,
          ),
        );
      case _CheckState.blocked:
        visual = Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: palette.field,
            shape: BoxShape.circle,
            border: Border.all(
              color: enabled
                  ? palette.outline
                  : palette.outline.withValues(alpha: 0.5),
              width: 1.6,
            ),
          ),
          child: Icon(
            Icons.close,
            size: 17,
            color: enabled ? palette.mutedText : palette.outline,
          ),
        );
    }
    return Semantics(
      button: true,
      enabled: enabled,
      checked: state == _CheckState.allowed,
      label: semanticLabel,
      child: InkResponse(
        onTap: onTap,
        radius: 22,
        child: SizedBox(width: 62, height: 44, child: Center(child: visual)),
      ),
    );
  }
}

class _DetailSwitch extends StatelessWidget {
  const _DetailSwitch({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.checked,
    required this.enabled,
    required this.palette,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool checked;
  final bool enabled;
  final AppPalette palette;
  final VoidCallback? onChanged;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onChanged,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(
              children: [
                Icon(icon, size: 19, color: palette.textSecondary),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          color: palette.text,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: palette.mutedText,
                        ),
                      ),
                    ],
                  ),
                ),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: 46,
                  height: 28,
                  decoration: BoxDecoration(
                    color: checked
                        ? palette.main
                        : palette.outline.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: AnimatedAlign(
                    duration: const Duration(milliseconds: 180),
                    alignment: checked
                        ? Alignment.centerRight
                        : Alignment.centerLeft,
                    child: Container(
                      width: 24,
                      height: 24,
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Color(0x33000000),
                            blurRadius: 3,
                            offset: Offset(0, 1),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 0.5, thickness: 0.5, color: palette.hairline),
        ],
      ),
    );
  }
}
