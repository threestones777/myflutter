import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:intaroado/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../services/app_theme.dart';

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
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = AppPalette.of(context);
    final canPop = Navigator.of(context).canPop();
    return Scaffold(
      backgroundColor: palette.bg,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(context, l10n, palette, canPop),
            Expanded(child: _buildContent(l10n, palette)),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context,
    AppLocalizations l10n,
    AppPalette palette,
    bool canPop,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
      child: Row(
        children: [
          if (canPop)
            IconButton(
              key: const ValueKey('network-back'),
              tooltip: MaterialLocalizations.of(context).backButtonTooltip,
              onPressed: () => Navigator.of(context).maybePop(),
              icon: Icon(Icons.arrow_back, color: palette.text),
            ),
          if (_searching)
            Expanded(
              child: TextField(
                key: const ValueKey('network-search-field'),
                controller: _searchController,
                autofocus: true,
                onChanged: (_) => setState(() {}),
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: palette.text,
                ),
                decoration: InputDecoration(
                  isDense: true,
                  border: InputBorder.none,
                  hintText: l10n.networkSearch,
                  hintStyle: TextStyle(
                    fontWeight: FontWeight.w400,
                    color: palette.mutedText,
                  ),
                ),
              ),
            )
          else
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  l10n.networkControl,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: palette.text,
                  ),
                ),
              ),
            ),
          IconButton(
            key: const ValueKey('network-search'),
            tooltip: _searching ? l10n.cancel : l10n.networkSearch,
            onPressed: () {
              setState(() {
                _searching = !_searching;
                if (!_searching) _searchController.clear();
              });
            },
            icon: Icon(
              _searching ? Icons.close : Icons.search,
              color: palette.text,
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
    );
  }

  Widget _buildContent(AppLocalizations l10n, AppPalette palette) {
    if (!_supported) {
      return Center(
        child: Text(
          l10n.networkAndroidOnly,
          style: TextStyle(color: palette.textSecondary),
        ),
      );
    }
    if (_loading) {
      return Center(child: CircularProgressIndicator(color: palette.accent));
    }
    if (_loadFailed) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              l10n.networkLoadFailed,
              style: TextStyle(color: palette.textSecondary),
            ),
            TextButton(
              onPressed: _load,
              style: TextButton.styleFrom(foregroundColor: palette.accent),
              child: Text(l10n.networkRetry),
            ),
          ],
        ),
      );
    }

    final query = _searchController.text.trim().toLowerCase();
    final tabApps = _apps.where((app) => app.system == _systemTab).toList();
    final visible = query.isEmpty
        ? tabApps
        : tabApps
              .where(
                (app) =>
                    app.label.toLowerCase().contains(query) ||
                    app.package.toLowerCase().contains(query),
              )
              .toList();
    final canChange = !_applying && !_lockdown;
    final interrupted =
        !setEquals(_blockedWifi, _appliedWifi) ||
        !setEquals(_blockedMobile, _appliedMobile);

    return Column(
      children: [
        _buildTabs(l10n, palette),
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
              ? Center(
                  child: Text(
                    l10n.networkNoApps,
                    style: TextStyle(fontSize: 14, color: palette.mutedText),
                  ),
                )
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
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 16,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? palette.accent : palette.textSecondary,
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
      child: Row(
        children: [
          tab(
            l10n.networkUserApps,
            !_systemTab,
            () => setState(() => _systemTab = false),
            const ValueKey('network-tab-user'),
          ),
          const SizedBox(width: 12),
          tab(
            l10n.networkSystemApps,
            _systemTab,
            () => setState(() => _systemTab = true),
            const ValueKey('network-tab-system'),
          ),
        ],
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
      padding: const EdgeInsets.only(bottom: 16),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 8, 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  l10n.networkAll,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: palette.text,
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
            onData: canChange ? () => _toggle(app.package, wifi: false) : null,
            onWifi: canChange ? () => _toggle(app.package, wifi: true) : null,
          ),
        const SizedBox(height: 8),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: TextButton.icon(
              onPressed: _openSettings,
              style: TextButton.styleFrom(foregroundColor: palette.accent),
              icon: const Icon(Icons.settings_outlined),
              label: Text(l10n.networkSettings),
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
      width: 52,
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
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: palette.textSecondary,
            ),
          ),
        ],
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
  final VoidCallback? onData;
  final VoidCallback? onWifi;

  @override
  Widget build(BuildContext context) {
    final icon = app.icon;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
      child: Row(
        children: [
          SizedBox(
            width: 40,
            height: 40,
            child: icon != null
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.memory(
                      icon,
                      width: 40,
                      height: 40,
                      fit: BoxFit.cover,
                      gaplessPlayback: true,
                    ),
                  )
                : Container(
                    decoration: BoxDecoration(
                      color: palette.field,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.android,
                      size: 24,
                      color: palette.mutedText,
                    ),
                  ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              app.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: palette.text,
              ),
            ),
          ),
          _CheckCircle(
            key: ValueKey('network-data-${app.package}'),
            state: mobileBlocked ? _CheckState.blocked : _CheckState.allowed,
            palette: palette,
            onTap: onData,
            semanticLabel:
                '${app.label} $dataLabel ${mobileBlocked ? blockLabel : allowLabel}',
          ),
          _CheckCircle(
            key: ValueKey('network-wifi-${app.package}'),
            state: wifiBlocked ? _CheckState.blocked : _CheckState.allowed,
            palette: palette,
            onTap: onWifi,
            semanticLabel:
                '${app.label} $wifiLabel ${wifiBlocked ? blockLabel : allowLabel}',
          ),
        ],
      ),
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
        final checkColor = palette.success.computeLuminance() > 0.45
            ? const Color(0xFF17301D)
            : Colors.white;
        visual = Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            color: enabled
                ? palette.success
                : Color.lerp(palette.bg, palette.success, 0.35),
            shape: BoxShape.circle,
          ),
          child: Icon(Icons.check, size: 18, color: checkColor),
        );
      case _CheckState.mixed:
        visual = Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: palette.outline, width: 1.6),
          ),
          child: Icon(
            Icons.remove,
            size: 16,
            color: enabled ? palette.textSecondary : palette.mutedText,
          ),
        );
      case _CheckState.blocked:
        visual = Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: enabled
                  ? palette.outline
                  : palette.outline.withValues(alpha: 0.5),
              width: 1.6,
            ),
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
        child: SizedBox(width: 44, height: 44, child: Center(child: visual)),
      ),
    );
  }
}
