import 'package:intaroado/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../services/app_theme.dart';
import 'theme_provider.dart';

class ThemeSettingsPage extends StatelessWidget {
  const ThemeSettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = AppPalette.of(context);
    final provider = context.watch<ThemeProvider>();

    return Scaffold(
      appBar: AppBar(title: Text(l10n.theme)),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            _SectionTitle(text: l10n.themeModeTitle),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: palette.outline.withValues(alpha: 0.5),
                ),
              ),
              child: Row(
                children: [
                  _ModeOption(
                    key: const ValueKey('theme-mode-auto'),
                    icon: Icons.brightness_auto,
                    label: l10n.themeAuto,
                    selected: provider.mode == ThemeMode.system,
                    onTap: () => provider.setMode(ThemeMode.system),
                  ),
                  _ModeOption(
                    key: const ValueKey('theme-mode-day'),
                    icon: Icons.light_mode_outlined,
                    label: l10n.themeDay,
                    selected: provider.mode == ThemeMode.light,
                    onTap: () => provider.setMode(ThemeMode.light),
                  ),
                  _ModeOption(
                    key: const ValueKey('theme-mode-night'),
                    icon: Icons.dark_mode_outlined,
                    label: l10n.themeNight,
                    selected: provider.mode == ThemeMode.dark,
                    onTap: () => provider.setMode(ThemeMode.dark),
                  ),
                ],
              ),
            ),
            if (provider.isAuto) ...[
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 1.5),
                    child: Icon(
                      Icons.info_outline,
                      size: 14,
                      color: palette.mutedText,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      l10n.themeAutoHint,
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.mutedText,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 20),
            _SectionTitle(text: l10n.themeDayThemes),
            const SizedBox(height: 8),
            _ThemeGrid(
              palettes: AppPalettes.day,
              selectedId: provider.dayPalette.id,
              onSelect: provider.selectDayPalette,
            ),
            const SizedBox(height: 20),
            _SectionTitle(text: l10n.themeNightThemes),
            const SizedBox(height: 8),
            _ThemeGrid(
              palettes: AppPalettes.night,
              selectedId: provider.nightPalette.id,
              onSelect: provider.selectNightPalette,
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Text(
      text,
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: palette.textSecondary,
      ),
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
    final foreground = selected ? palette.onMain : palette.textSecondary;
    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: selected ? palette.main : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 18, color: foreground),
                const SizedBox(height: 4),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: foreground,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ThemeGrid extends StatelessWidget {
  const _ThemeGrid({
    required this.palettes,
    required this.selectedId,
    required this.onSelect,
  });

  final List<AppPalette> palettes;
  final String selectedId;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 1.55,
      children: [
        for (final palette in palettes)
          _ThemeTile(
            palette: palette,
            selected: palette.id == selectedId,
            onTap: () => onSelect(palette.id),
          ),
      ],
    );
  }
}

class _ThemeTile extends StatelessWidget {
  const _ThemeTile({
    required this.palette,
    required this.selected,
    required this.onTap,
  });

  final AppPalette palette;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final languageCode = Localizations.localeOf(context).languageCode;
    final borderColor = selected ? palette.accent : palette.outline;

    return Material(
      color: palette.bg,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('theme-option-${palette.id}'),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor, width: selected ? 2 : 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      palette.localizedName(languageCode),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.text,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        height: 1.3,
                      ),
                    ),
                  ),
                  if (selected) ...[
                    const SizedBox(width: 4),
                    Icon(Icons.check_circle, size: 18, color: palette.accent),
                  ],
                ],
              ),
              const Spacer(),
              Row(
                children: [
                  for (final color in [
                    palette.main,
                    palette.accent,
                    palette.link,
                    palette.surface,
                    palette.text,
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 5),
                      child: Container(
                        width: 14,
                        height: 14,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: palette.outline.withValues(alpha: 0.7),
                            width: 0.5,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
