import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'l10n/app_localizations.dart';
import './pages/language_provider.dart';
import './pages/theme_provider.dart';
import './pages/home_page.dart';
import 'services/app_theme.dart';
import 'services/phone_sms_service.dart';
import 'services/splash_blessings.dart';
import 'services/system_fonts.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SharedPreferences? preferences;
  try {
    preferences = await SharedPreferences.getInstance();
  } on Exception catch (error) {
    debugPrint('Could not load the language preference: $error');
  }
  await SplashBlessings.load();
  runApp(MyApp(preferences: preferences));
}

class MyApp extends StatefulWidget {
  const MyApp({super.key, this.preferences});

  final SharedPreferences? preferences;

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  AppLifecycleListener? _fontListener;
  String? _systemFamily;
  int _fontRequest = 0;

  @override
  void initState() {
    super.initState();
    if (SystemFontsService.supported) {
      _fontListener = AppLifecycleListener(onResume: _refreshSystemFont);
      unawaited(_refreshSystemFont());
    }
  }

  Future<void> _refreshSystemFont() async {
    final request = ++_fontRequest;
    final family = await SystemFontsService.currentFamily();
    if (!mounted || request != _fontRequest || family == _systemFamily) return;
    setState(() => _systemFamily = family);
  }

  @override
  void dispose() {
    _fontListener?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (context) => LanguageProvider(widget.preferences),
        ),
        ChangeNotifierProvider(
          create: (context) => ThemeProvider(widget.preferences),
        ),
      ],
      builder: (context, _) {
        final locale = context.watch<LanguageProvider>().locale;
        final themeProvider = context.watch<ThemeProvider>();
        return MaterialApp(
          locale: locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          title: 'InTaroAdo',
          theme: buildAppTheme(
            themeProvider.dayPalette,
            fontFamily: _systemFamily,
          ),
          darkTheme: buildAppTheme(
            themeProvider.nightPalette,
            fontFamily: _systemFamily,
          ),
          themeMode: themeProvider.mode,
          builder: (context, child) =>
              _InCallThemeSync(child: child ?? const SizedBox.shrink()),
          home: HomePage(),
        );
      },
    );
  }
}

/// Sends the effective palette to the native in-call screen whenever it
/// changes (theme switch, day/night switch), so native UI follows the theme.
class _InCallThemeSync extends StatefulWidget {
  const _InCallThemeSync({required this.child});

  final Widget child;

  @override
  State<_InCallThemeSync> createState() => _InCallThemeSyncState();
}

class _InCallThemeSyncState extends State<_InCallThemeSync> {
  AppPalette? _synced;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    if (!identical(palette, _synced)) {
      _synced = palette;
      unawaited(PhoneSmsService.syncInCallTheme(palette));
    }
    return widget.child;
  }
}
