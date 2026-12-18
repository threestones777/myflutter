import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'l10n/app_localizations.dart';
import './pages/language_provider.dart';
import './pages/theme_provider.dart';
import './pages/home_page.dart';
import 'pages/splash_screen.dart';
import 'services/app_theme.dart';
import 'services/phone_sms_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SharedPreferences? preferences;
  try {
    preferences = await SharedPreferences.getInstance();
  } on Exception catch (error) {
    debugPrint('Could not load the language preference: $error');
  }
  runApp(MyApp(preferences: preferences));
}

class MyApp extends StatelessWidget {
  const MyApp({super.key, this.preferences});

  final SharedPreferences? preferences;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (context) => LanguageProvider(preferences),
        ),
        ChangeNotifierProvider(create: (context) => ThemeProvider(preferences)),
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
          theme: buildAppTheme(themeProvider.dayPalette),
          darkTheme: buildAppTheme(themeProvider.nightPalette),
          themeMode: themeProvider.mode,
          builder: (context, child) =>
              _InCallThemeSync(child: child ?? const SizedBox.shrink()),
          initialRoute: '/splash', // 设置初始路由为启动页
          routes: {
            '/splash': (context) => SplashScreen(), // 添加启动页路由
            '/': (context) => HomePage(), // 首页路由
          },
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
