import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:intaroado/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

typedef _NetworkApp = ({
  String package,
  String name,
  IconData icon,
  Color iconBackground,
});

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

  _NetworkStatus? _status;
  bool _loading = true;
  bool _applying = false;

  @override
  void initState() {
    super.initState();
    if (_supported) {
      WidgetsBinding.instance.addObserver(this);
      _channel.setMethodCallHandler(_onNativeCall);
      _refresh();
    }
  }

  @override
  void dispose() {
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

  Future<void> _onNativeCall(MethodCall call) async {
    if (call.method == 'statusChanged' && mounted) {
      final status = _NetworkStatus.fromMap(call.arguments as Map);
      setState(() {
        _status = status;
        _loading = false;
      });
    }
  }

  Future<void> _refresh() async {
    try {
      final data = await _channel.invokeMapMethod<Object?, Object?>(
        'getStatus',
      );
      if (mounted) setState(() => _status = _NetworkStatus.fromMap(data!));
    } on PlatformException {
      // A previously confirmed status is still useful when refresh fails.
    } on MissingPluginException {
      if (mounted) setState(() => _status = null);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _apply(Set<String> blocked) async {
    if (_applying) return;
    setState(() => _applying = true);
    try {
      final data = await _channel.invokeMapMethod<Object?, Object?>(
        'setBlockedApps',
        blocked.toList(),
      );
      if (mounted) setState(() => _status = _NetworkStatus.fromMap(data!));
    } on PlatformException catch (error) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      _showError(
        error.code == 'permission_denied'
            ? l10n.networkPermissionDenied
            : l10n.networkApplyFailed,
      );
    } finally {
      if (mounted) setState(() => _applying = false);
    }
  }

  Future<void> _openSettings() async {
    try {
      await _channel.invokeMethod<void>('openVpnSettings');
    } on PlatformException {
      if (mounted) _showError(AppLocalizations.of(context).networkApplyFailed);
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (!_supported) {
      return Center(child: Text(l10n.networkAndroidOnly));
    }
    final status = _status;
    if (status == null) {
      if (_loading) return const Center(child: CircularProgressIndicator());
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l10n.networkLoadFailed),
            TextButton(onPressed: _refresh, child: Text(l10n.networkRetry)),
          ],
        ),
      );
    }

    final apps = <_NetworkApp>[
      (
        package: 'com.jingdong.app.mall',
        name: l10n.networkJd,
        icon: Icons.shopping_bag_outlined,
        iconBackground: Color(0xFFC7473B),
      ),
      (
        package: 'com.sankuai.meituan',
        name: l10n.networkMeituan,
        icon: Icons.restaurant_outlined,
        iconBackground: Color(0xFFF7C14A),
      ),
      (
        package: 'com.taobao.taobao',
        name: l10n.networkTaobao,
        icon: Icons.storefront_outlined,
        iconBackground: Color(0xFFE99258),
      ),
      (
        package: 'me.ele',
        name: l10n.networkFlash,
        icon: Icons.delivery_dining_outlined,
        iconBackground: Color(0xFFF1AB40),
      ),
      (
        package: 'com.taobao.litetao',
        name: l10n.networkTaobaoDeals,
        icon: Icons.local_offer_outlined,
        iconBackground: Color(0xFFE98240),
      ),
      (
        package: 'com.baidu.netdisk',
        name: l10n.networkBaiduDrive,
        icon: Icons.cloud_outlined,
        iconBackground: Color(0xFF3D79C5),
      ),
      (
        package: 'com.quark.browser',
        name: l10n.networkQuark,
        icon: Icons.explore_outlined,
        iconBackground: Color(0xFF377EC0),
      ),
      (
        package: 'com.netease.cloudmusic',
        name: l10n.networkNeteaseMusic,
        icon: Icons.music_note_outlined,
        iconBackground: Color(0xFFBF493F),
      ),
      (
        package: 'com.xunlei.downloadprovider',
        name: l10n.networkXunlei,
        icon: Icons.download_outlined,
        iconBackground: Color(0xFF5070C7),
      ),
    ];
    final installed = {
      for (final app in apps)
        if (status.installed.contains(app.package)) app.package,
    };
    final requested = status.requested.intersection(installed);
    final blocked = status.blocked.intersection(installed);
    final interrupted = !setEquals(requested, blocked);
    final canChange = !_applying && !status.lockdown;
    return ColoredBox(
      color: const Color(0xFFF4F6F5),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 92),
            children: [
              Card(
                margin: EdgeInsets.zero,
                color: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        status.lockdown
                            ? l10n.networkLockdown
                            : interrupted
                            ? l10n.networkInterrupted
                            : blocked.isEmpty
                            ? l10n.networkInactive
                            : l10n.networkActive(blocked.length),
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          OutlinedButton(
                            onPressed: canChange && requested.isNotEmpty
                                ? () => _apply({})
                                : null,
                            child: Text(l10n.networkAllowAll),
                          ),
                          FilledButton(
                            onPressed:
                                canChange &&
                                    installed.isNotEmpty &&
                                    !setEquals(installed, blocked)
                                ? () => _apply(installed)
                                : null,
                            child: Text(l10n.networkBlockAll),
                          ),
                          if (interrupted && canChange)
                            TextButton(
                              onPressed: () => _apply(requested),
                              child: Text(l10n.networkRestore),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              if (_applying)
                const LinearProgressIndicator()
              else
                const SizedBox(height: 4),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Wrap(
                  spacing: 16,
                  runSpacing: 8,
                  children: [
                    for (final (state, label) in [
                      (_NetworkCardState.allowed, l10n.networkAllow),
                      (_NetworkCardState.blocked, l10n.networkBlock),
                    ])
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 13,
                            height: 13,
                            decoration: BoxDecoration(
                              color: state.background,
                              border: Border.all(color: state.border),
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            label,
                            style: Theme.of(context).textTheme.labelMedium,
                          ),
                        ],
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              GridView.count(
                crossAxisCount: 3,
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
                mainAxisExtent:
                    56 + 76 * (MediaQuery.textScalerOf(context).scale(13) / 13),
                shrinkWrap: true,
                primary: false,
                padding: EdgeInsets.zero,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  for (final app in apps)
                    _NetworkAppCard(
                      app: app,
                      state: !installed.contains(app.package)
                          ? _NetworkCardState.unavailable
                          : blocked.contains(app.package)
                          ? _NetworkCardState.blocked
                          : _NetworkCardState.allowed,
                      onTap: canChange && installed.contains(app.package)
                          ? () {
                              final next = {...blocked};
                              if (!next.remove(app.package)) {
                                next.add(app.package);
                              }
                              _apply(next);
                            }
                          : null,
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: _openSettings,
                  icon: const Icon(Icons.settings_outlined),
                  label: Text(l10n.networkSettings),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum _NetworkCardState {
  allowed(Color(0xFFF0FAF3), Color(0xFF5C9B73)),
  blocked(Color(0xFFFFF0EC), Color(0xFFC16A5D)),
  unavailable(Colors.white, Color(0xFFDCE2DE));

  const _NetworkCardState(this.background, this.border);

  final Color background;
  final Color border;
}

class _NetworkAppCard extends StatelessWidget {
  const _NetworkAppCard({
    required this.app,
    required this.state,
    required this.onTap,
  });

  final _NetworkApp app;
  final _NetworkCardState state;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final unavailable = state == _NetworkCardState.unavailable;
    final status = switch (state) {
      _NetworkCardState.allowed => l10n.networkAllow,
      _NetworkCardState.blocked => l10n.networkBlock,
      _NetworkCardState.unavailable => l10n.networkNotInstalled,
    };
    final iconBackground = unavailable
        ? const Color(0xFFE9EEEB)
        : app.iconBackground;
    final iconForeground = unavailable
        ? const Color(0xFF596760)
        : ThemeData.estimateBrightnessForColor(iconBackground) ==
              Brightness.dark
        ? Colors.white
        : const Color(0xFF442906);

    return Semantics(
      excludeSemantics: true,
      button: true,
      enabled: onTap != null,
      label: app.name,
      value: status,
      onTap: onTap,
      child: Material(
        key: ValueKey(app.package),
        color: state.background,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: state.border, width: unavailable ? 1 : 1.5),
        ),
        child: InkWell(
          onTap: onTap,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircleAvatar(
                    radius: 17,
                    backgroundColor: iconBackground,
                    child: Icon(app.icon, color: iconForeground, size: 19),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    app.name,
                    textAlign: TextAlign.center,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontSize: 13,
                      height: 1.2,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (unavailable) ...[
                    const SizedBox(height: 4),
                    Text(
                      status,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontSize: 11,
                        height: 1.2,
                        color: const Color(0xFF596760),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NetworkStatus {
  _NetworkStatus.fromMap(Map<Object?, Object?> map)
    : installed = (map['installed'] as List).cast<String>().toSet(),
      requested = (map['requested'] as List).cast<String>().toSet(),
      blocked = (map['blocked'] as List).cast<String>().toSet(),
      lockdown = map['lockdown'] == true;

  final Set<String> installed;
  final Set<String> requested;
  final Set<String> blocked;
  final bool lockdown;
}
