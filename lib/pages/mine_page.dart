import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:intaroado/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../services/app_theme.dart';
import 'language_provider.dart';
import 'theme_provider.dart';
import 'theme_settings.dart';

class MinePage extends StatelessWidget {
  const MinePage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context);
    final palette = AppPalette.of(context);
    final themeProvider = context.watch<ThemeProvider>();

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
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              top: -statusBar,
              left: 0,
              right: 0,
              bottom: 0,
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [palette.main, palette.heroEnd],
                      ),
                    ),
                    padding: EdgeInsets.fromLTRB(16, statusBar + 16, 16, 16),
                    child: Column(
                      children: [
                        const SizedBox(height: 16),
                        ClipPath(
                          clipper: const _PentagonClipper(),
                          child: Image.asset(
                            'assets/app_icon.png',
                            width: 100.0,
                            height: 100.0,
                            fit: BoxFit.cover,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          l10n.userWelcome('王振磊'),
                          style: TextStyle(
                            color: palette.onMain,
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                    child: _Card(
                      palette: palette,
                      children: [
                        ListTile(
                          leading: Icon(Icons.language, color: palette.accent),
                          title: Text(
                            l10n.language,
                            style: TextStyle(color: palette.text),
                          ),
                          subtitle: Text(
                            locale.languageCode == 'zh'
                                ? l10n.chinese
                                : l10n.english,
                            style: TextStyle(color: palette.textSecondary),
                          ),
                          trailing: Icon(
                            Icons.chevron_right,
                            color: palette.mutedText,
                          ),
                          onTap: () => _showLanguageDialog(context, locale),
                        ),
                        _divider(palette),
                        ListTile(
                          key: const ValueKey('settings-theme-entry'),
                          leading: Icon(
                            Icons.palette_outlined,
                            color: palette.accent,
                          ),
                          title: Text(
                            l10n.theme,
                            style: TextStyle(color: palette.text),
                          ),
                          subtitle: Text(
                            _themeSummary(
                              themeProvider,
                              l10n,
                              locale.languageCode,
                            ),
                            style: TextStyle(color: palette.textSecondary),
                          ),
                          trailing: Icon(
                            Icons.chevron_right,
                            color: palette.mutedText,
                          ),
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const ThemeSettingsPage(),
                            ),
                          ),
                        ),
                        _divider(palette),
                        _menuTile(
                          context,
                          palette,
                          icon: Icons.exit_to_app,
                          title: l10n.exitApp,
                          onTap: () => _showExitConfirmationDialog(context),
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
    );
  }

  Widget _menuTile(
    BuildContext context,
    AppPalette palette, {
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  }) {
    return ListTile(
      leading: Icon(icon, color: palette.accent),
      title: Text(title, style: TextStyle(color: palette.text)),
      trailing: Icon(Icons.chevron_right, color: palette.mutedText),
      onTap: onTap,
    );
  }

  Widget _divider(AppPalette palette) => Divider(
    height: 1,
    indent: 16,
    endIndent: 16,
    color: palette.outline.withValues(alpha: 0.6),
  );

  String _themeSummary(
    ThemeProvider provider,
    AppLocalizations l10n,
    String languageCode,
  ) {
    final day = provider.dayPalette.localizedName(languageCode);
    final night = provider.nightPalette.localizedName(languageCode);
    return switch (provider.mode) {
      ThemeMode.system => '${l10n.themeAuto} · $day / $night',
      ThemeMode.light => '${l10n.themeDay} · $day',
      ThemeMode.dark => '${l10n.themeNight} · $night',
    };
  }

  Future<void> _showLanguageDialog(BuildContext context, Locale locale) async {
    var selection = locale;
    final palette = AppPalette.of(context);
    final result = await showDialog<Locale>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          final l10n = AppLocalizations.of(context);
          return AlertDialog(
            backgroundColor: palette.surface,
            title: Text(l10n.selectLanguage),
            content: RadioGroup<Locale>(
              groupValue: selection,
              onChanged: (value) {
                if (value != null) setDialogState(() => selection = value);
              },
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  RadioListTile<Locale>(
                    value: const Locale('zh'),
                    title: Text('中文', style: TextStyle(color: palette.text)),
                    activeColor: palette.main,
                  ),
                  RadioListTile<Locale>(
                    value: const Locale('en'),
                    title: Text(
                      'English',
                      style: TextStyle(color: palette.text),
                    ),
                    activeColor: palette.main,
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(l10n.cancel),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, selection),
                child: Text(l10n.confirm),
              ),
            ],
          );
        },
      ),
    );
    if (result != null && context.mounted) {
      await context.read<LanguageProvider>().changeLanguage(result);
    }
  }

  void _showExitConfirmationDialog(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.confirmExit),
        content: Text(l10n.exitQuestion),
        actions: [
          Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(l10n.cancel),
                ),
                const SizedBox(width: 16),
                TextButton(
                  onPressed: () {
                    Navigator.pop(context);
                    exit(0);
                  },
                  child: Text(l10n.confirmExit),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PentagonClipper extends CustomClipper<Path> {
  const _PentagonClipper();

  @override
  Path getClip(Size size) {
    final double bottomExtent = math.cos(math.pi / 5);
    final double r = math.min(
      size.width / (2 * math.cos(math.pi / 10)),
      size.height / (1 + bottomExtent),
    );
    final double cx = size.width / 2;
    final double cy = size.height / 2 + r * (1 - bottomExtent) / 2;
    final points = <Offset>[
      for (var i = 0; i < 5; i += 1)
        Offset(
          cx + r * math.cos(-math.pi / 2 + i * 2 * math.pi / 5),
          cy + r * math.sin(-math.pi / 2 + i * 2 * math.pi / 5),
        ),
    ];
    const double corner = 0.16;
    final path = Path();
    for (var i = 0; i < points.length; i += 1) {
      final current = points[i];
      final prev = points[(i + points.length - 1) % points.length];
      final next = points[(i + 1) % points.length];
      final start = Offset.lerp(current, prev, corner)!;
      final end = Offset.lerp(current, next, corner)!;
      if (i == 0) {
        path.moveTo(start.dx, start.dy);
      } else {
        path.lineTo(start.dx, start.dy);
      }
      path.quadraticBezierTo(current.dx, current.dy, end.dx, end.dy);
    }
    return path..close();
  }

  @override
  bool shouldReclip(_PentagonClipper oldClipper) => false;
}

class _Card extends StatelessWidget {
  const _Card({required this.palette, required this.children});

  final AppPalette palette;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      color: palette.surface,
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Column(children: children),
    );
  }
}
