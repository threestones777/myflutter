import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:intaroado/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../services/app_theme.dart';
import '../widgets/app_toast.dart';
import '../widgets/sheet_frame.dart';
import 'theme_provider.dart';

class ThemeSettingsSheet extends StatelessWidget {
  const ThemeSettingsSheet({super.key});

  @override
  Widget build(BuildContext context) {
    return FractionallySizedBox(
      heightFactor: 0.9,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        resizeToAvoidBottomInset: false,
        body: const _ThemeSheetBody(),
      ),
    );
  }
}

class _ThemeSheetBody extends StatelessWidget {
  const _ThemeSheetBody();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = AppPalette.of(context);
    final provider = context.watch<ThemeProvider>();
    final languageCode = Localizations.localeOf(context).languageCode;
    final showDay = provider.mode != ThemeMode.dark;
    final showNight = provider.mode != ThemeMode.light;
    final activeSubtitle = switch (provider.mode) {
      ThemeMode.system => l10n.themeActiveAutoSubtitle(
        palette.isDark ? l10n.themeNightThemes : l10n.themeDayThemes,
      ),
      ThemeMode.light => l10n.themeActiveDaySubtitle,
      ThemeMode.dark => l10n.themeActiveNightSubtitle,
    };
    final segmentedBg = palette.isDark
        ? Color.lerp(palette.bg, Colors.white, 0.07)!
        : Color.lerp(palette.bg, palette.main, 0.14)!;

    return SheetFrame(
      title: l10n.theme,
      description: l10n.themeFootnote,
      child: Expanded(
        child: ListView(
          key: const ValueKey('theme-sheet-list'),
          padding: const EdgeInsets.only(bottom: 12),
          children: [
            _SectionLabel(l10n.themeModeTitle),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: segmentedBg,
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: palette.hairline),
                ),
                child: Row(
                  children: [
                    _ModeOption(
                      key: const ValueKey('theme-mode-auto'),
                      icon: Icons.brightness_auto,
                      label: l10n.themeAuto,
                      selected: provider.mode == ThemeMode.system,
                      onTap: () => _selectMode(
                        context,
                        ThemeMode.system,
                        l10n.themeModeAutoToast,
                      ),
                    ),
                    _ModeOption(
                      key: const ValueKey('theme-mode-day'),
                      icon: Icons.light_mode_outlined,
                      label: l10n.themeDay,
                      selected: provider.mode == ThemeMode.light,
                      onTap: () => _selectMode(
                        context,
                        ThemeMode.light,
                        l10n.themeModeDayToast,
                      ),
                    ),
                    _ModeOption(
                      key: const ValueKey('theme-mode-night'),
                      icon: Icons.dark_mode_outlined,
                      label: l10n.themeNight,
                      selected: provider.mode == ThemeMode.dark,
                      onTap: () => _selectMode(
                        context,
                        ThemeMode.dark,
                        l10n.themeModeNightToast,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (showDay) ...[
              _SectionLabel(l10n.themeDayThemes),
              _ThemeGrid(
                palettes: AppPalettes.day,
                selectedId: provider.dayPalette.id,
                onSelect: (item) =>
                    _applyPalette(context, item, l10n.themeDayThemes),
              ),
            ],
            if (showNight) ...[
              _SectionLabel(l10n.themeNightThemes),
              _ThemeGrid(
                palettes: AppPalettes.night,
                selectedId: provider.nightPalette.id,
                onSelect: (item) =>
                    _applyPalette(context, item, l10n.themeNightThemes),
              ),
            ],
            _TokensCard(
              palette: palette,
              themeName: palette.localizedName(languageCode),
              subtitle: activeSubtitle,
              languageCode: languageCode,
              onCopy: (color) => _copyHex(context, color),
              onReset: () => _resetDefaults(context),
            ),
          ],
        ),
      ),
    );
  }

  void _showSnack(BuildContext context, String message) {
    AppToast.show(context, message);
  }

  void _selectMode(BuildContext context, ThemeMode mode, String message) {
    context.read<ThemeProvider>().setMode(mode);
    _showSnack(context, message);
  }

  Future<void> _applyPalette(
    BuildContext context,
    AppPalette item,
    String groupLabel,
  ) async {
    final l10n = AppLocalizations.of(context);
    final provider = context.read<ThemeProvider>();
    if (AppPalettes.day.contains(item)) {
      await provider.selectDayPalette(item.id);
    } else {
      await provider.selectNightPalette(item.id);
    }
    if (!context.mounted) return;
    final languageCode = Localizations.localeOf(context).languageCode;
    _showSnack(
      context,
      l10n.themeApplied(groupLabel, item.localizedName(languageCode)),
    );
  }

  Future<void> _resetDefaults(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    await context.read<ThemeProvider>().resetDefaults();
    if (!context.mounted) return;
    _showSnack(context, l10n.themeResetDone);
  }

  Future<void> _copyHex(BuildContext context, Color color) async {
    final l10n = AppLocalizations.of(context);
    final hex = _hex(color);
    await Clipboard.setData(ClipboardData(text: hex));
    if (!context.mounted) return;
    _showSnack(context, l10n.themeHexCopied(hex));
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 9),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: palette.mutedText,
          letterSpacing: 0.2,
        ),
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
    final foreground = selected ? palette.onMain : palette.mutedText;
    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
            height: 46,
            decoration: BoxDecoration(
              color: selected ? palette.main : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
              boxShadow: selected
                  ? [
                      BoxShadow(
                        color: Colors.black.withValues(
                          alpha: palette.isDark ? 0.32 : 0.16,
                        ),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ]
                  : const [],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 17, color: foreground),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: foreground,
                    letterSpacing: 0.2,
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
  final ValueChanged<AppPalette> onSelect;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: palettes.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        mainAxisExtent: 112,
      ),
      itemBuilder: (context, index) {
        final palette = palettes[index];
        return _ThemeTile(
          palette: palette,
          selected: palette.id == selectedId,
          onTap: () => onSelect(palette),
        );
      },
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
    final name = palette.localizedName(languageCode);
    final pick = palette.accent;
    final longName = name.length > 6;
    final lineColor = palette.isDark
        ? Colors.white.withValues(alpha: 0.07)
        : Colors.black.withValues(alpha: 0.10);
    final dotLine = palette.isDark
        ? Colors.white.withValues(alpha: 0.16)
        : Colors.black.withValues(alpha: 0.10);

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(15),
        boxShadow: selected
            ? [
                BoxShadow(
                  color: pick.withValues(alpha: palette.isDark ? 0.38 : 0.45),
                  blurRadius: 14,
                  spreadRadius: -6,
                  offset: const Offset(0, 4),
                ),
              ]
            : const [],
      ),
      child: Material(
        color: palette.bg,
        borderRadius: BorderRadius.circular(15),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey('theme-option-${palette.id}'),
          onTap: onTap,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Container(
                padding: EdgeInsets.fromLTRB(
                  selected ? 13 : 14,
                  selected ? 12 : 13,
                  selected ? 13 : 14,
                  selected ? 13 : 14,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(
                    color: selected ? pick : lineColor,
                    width: selected ? 2 : 1,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Padding(
                      padding: EdgeInsets.only(right: selected ? 20 : 0),
                      child: Text(
                        name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: palette.text,
                          fontSize: longName ? 13.5 : 15,
                          fontWeight: FontWeight.w600,
                          height: 1.28,
                          letterSpacing: 0.1,
                        ),
                      ),
                    ),
                    Wrap(
                      spacing: 7,
                      children: [
                        for (final color in [
                          palette.main,
                          palette.accent,
                          palette.link,
                          palette.surface,
                          palette.text,
                        ])
                          Container(
                            width: 15,
                            height: 15,
                            decoration: BoxDecoration(
                              color: color,
                              shape: BoxShape.circle,
                              border: Border.all(color: dotLine),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              if (selected)
                Positioned(
                  top: 9,
                  right: 10,
                  child: Container(
                    width: 19,
                    height: 19,
                    decoration: BoxDecoration(
                      color: pick,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.check_rounded,
                      size: 13,
                      color: palette.onAccent,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TokensCard extends StatelessWidget {
  const _TokensCard({
    required this.palette,
    required this.themeName,
    required this.subtitle,
    required this.languageCode,
    required this.onCopy,
    required this.onReset,
  });

  final AppPalette palette;
  final String themeName;
  final String subtitle;
  final String languageCode;
  final ValueChanged<Color> onCopy;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final bodyBgRatio = _contrastRatio(palette.text, palette.bg);
    final bodyCardRatio = _contrastRatio(palette.text, palette.surface);
    final onMainRatio = _contrastRatio(Colors.white, palette.main);
    final worst = math.min(bodyBgRatio, bodyCardRatio);
    final badge = worst >= 7
        ? 'AAA'
        : worst >= 4.5
        ? 'AA'
        : l10n.themeContrastLow;
    final badgeColor = worst >= 4.5 ? palette.main : palette.danger;
    final chipBg = palette.isDark
        ? Colors.white.withValues(alpha: 0.07)
        : Colors.black.withValues(alpha: 0.05);

    final tokens = <(String, String, Color)>[
      ('main', l10n.themeTokenMain, palette.main),
      ('accent', l10n.themeTokenAccent, palette.accent),
      ('bg', l10n.themeTokenBg, palette.bg),
      ('text', l10n.themeTokenText, palette.text),
    ];

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 18, 16, 0),
      padding: const EdgeInsets.fromLTRB(16, 15, 16, 13),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.hairline),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: palette.isDark ? 0.22 : 0.08),
            blurRadius: 20,
            spreadRadius: -10,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      themeName,
                      key: const ValueKey('theme-active-name'),
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: palette.text,
                        letterSpacing: 0.2,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: TextStyle(fontSize: 12, color: palette.mutedText),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: badgeColor),
                ),
                child: Text(
                  badge,
                  key: const ValueKey('theme-contrast-badge'),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.4,
                    color: badgeColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 13),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _WallpaperThumb(
                palette: palette,
                name: themeName,
                languageCode: languageCode,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: SizedBox(
                  height: 150,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      for (final token in tokens)
                        _TokenRow(
                          key: ValueKey('theme-token-${token.$1}'),
                          label: token.$2,
                          color: token.$3,
                          onTap: () => onCopy(token.$3),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(height: 1, color: palette.hairline),
          const SizedBox(height: 11),
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _RatioChip(
                      label: l10n.themeRatioBodyBg,
                      ratio: bodyBgRatio,
                      background: chipBg,
                    ),
                    _RatioChip(
                      label: l10n.themeRatioBodyCard,
                      ratio: bodyCardRatio,
                      background: chipBg,
                    ),
                    _RatioChip(
                      label: l10n.themeRatioOnMain,
                      ratio: onMainRatio,
                      background: chipBg,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              TextButton(
                key: const ValueKey('theme-reset'),
                onPressed: onReset,
                style: TextButton.styleFrom(
                  foregroundColor: palette.main,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  minimumSize: const Size(0, 32),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(9),
                    side: BorderSide(
                      color: palette.main.withValues(alpha: 0.34),
                    ),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                child: Text(l10n.themeResetDefaults),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TokenRow extends StatelessWidget {
  const _TokenRow({
    super.key,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          child: Row(
            children: [
              Container(
                width: 19,
                height: 19,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: Colors.black.withValues(alpha: 0.14),
                  ),
                ),
              ),
              const SizedBox(width: 9),
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 34),
                child: Text(
                  label,
                  style: TextStyle(fontSize: 11.5, color: palette.mutedText),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                _hex(color),
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: palette.text,
                  letterSpacing: 0.3,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RatioChip extends StatelessWidget {
  const _RatioChip({
    required this.label,
    required this.ratio,
    required this.background,
  });

  final String label;
  final double ratio;
  final Color background;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final value = '${ratio.toStringAsFixed(1)}:1';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text.rich(
        TextSpan(
          style: TextStyle(fontSize: 11, color: palette.text),
          children: [
            TextSpan(text: '$label '),
            TextSpan(
              text: value,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}

class _WallpaperThumb extends StatelessWidget {
  const _WallpaperThumb({
    required this.palette,
    required this.name,
    required this.languageCode,
  });

  final AppPalette palette;
  final String name;
  final String languageCode;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    return Container(
      width: 84,
      height: 150,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(13),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.32),
            blurRadius: 14,
            spreadRadius: -8,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(13),
        child: Stack(
          fit: StackFit.expand,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color.lerp(palette.main, Colors.white, 0.18)!,
                    palette.main,
                    palette.heroEnd,
                  ],
                ),
              ),
            ),
            Positioned(
              top: -16,
              right: -20,
              child: _Blob(
                size: 66,
                color: Colors.white.withValues(alpha: 0.18),
              ),
            ),
            Positioned(
              top: 42,
              left: -20,
              child: _Blob(
                size: 52,
                color: palette.accent.withValues(alpha: 0.38),
              ),
            ),
            Positioned(
              bottom: 22,
              right: -14,
              child: _Blob(
                size: 56,
                color: palette.accent.withValues(alpha: 0.26),
              ),
            ),
            Positioned(
              bottom: -22,
              left: 2,
              child: _Blob(
                size: 70,
                color: Colors.black.withValues(alpha: 0.14),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 62,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.34),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              top: 9,
              left: 9,
              child: Container(
                constraints: const BoxConstraints(maxWidth: 66),
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.86),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF2B2B22),
                    height: 1.2,
                  ),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 10,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _clock(now),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 23,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.5,
                      height: 1.05,
                      shadows: [
                        Shadow(
                          color: Colors.black45,
                          blurRadius: 6,
                          offset: Offset(0, 1),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _shortDate(now, languageCode),
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.9),
                      fontSize: 9.5,
                      height: 1.2,
                      shadows: const [
                        Shadow(
                          color: Colors.black38,
                          blurRadius: 4,
                          offset: Offset(0, 1),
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
}

class _Blob extends StatelessWidget {
  const _Blob({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

String _hex(Color color) {
  final rgb = color.toARGB32() & 0xFFFFFF;
  return '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
}

double _contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = math.max(la, lb);
  final lo = math.min(la, lb);
  return (hi + 0.05) / (lo + 0.05);
}

String _clock(DateTime time) =>
    '${time.hour.toString().padLeft(2, '0')}:'
    '${time.minute.toString().padLeft(2, '0')}';

String _shortDate(DateTime date, String languageCode) {
  if (languageCode == 'zh') {
    const weekdays = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
    return '${date.month}月${date.day}日 ${weekdays[date.weekday - 1]}';
  }
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  return '${months[date.month - 1]} ${date.day} ${weekdays[date.weekday - 1]}';
}
