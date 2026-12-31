import 'package:intaroado/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

Widget localizedApp(Widget home, {ThemeData? theme}) => MaterialApp(
  theme: theme,
  locale: const Locale('zh'),
  supportedLocales: AppLocalizations.supportedLocales,
  localizationsDelegates: const [
    AppLocalizations.delegate,
    ...GlobalMaterialLocalizations.delegates,
  ],
  home: Scaffold(body: home),
);
