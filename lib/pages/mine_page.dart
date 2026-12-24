import 'dart:io';
import 'dart:ui' as ui;

import 'package:intaroado/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../services/app_theme.dart';
import '../services/greeting.dart';
import '../services/lunar_calendar.dart';
import '../services/splash_blessings.dart';
import '../widgets/app_toast.dart';
import '../widgets/glass.dart';
import '../widgets/hexagon_image.dart';
import '../widgets/sheet_frame.dart';
import 'language_provider.dart';
import 'theme_provider.dart';
import 'theme_settings.dart';

class MinePage extends StatelessWidget {
  const MinePage({super.key, this.now});

  /// 固定时间用于测试；为空时使用当前时间。
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = AppPalette.of(context);
    final language = Localizations.localeOf(context).languageCode == 'en'
        ? 'en'
        : 'zh';
    final current = now ?? DateTime.now();
    final dayNumber = _dayOfYear(current);
    final blessing = SplashBlessings.forDay(dayNumber);
    final onHero = palette.backdropIconBrightness;
    final shadowBase = Color.lerp(palette.heroEnd, Colors.black, 0.45)!;
    final onBackdrop = palette.onBackdrop;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return ListView(
      padding: EdgeInsets.only(bottom: bottomInset + 24),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 24, 22, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.center,
                child: HexagonImage(
                  assetPath: 'assets/app_icon.png',
                  size: 66,
                  shadowColor: shadowBase.withValues(alpha: 0.38),
                  shadowOffset: 9,
                  shadowBlur: 9,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                _dateLine(current, l10n, language == 'en'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: onBackdrop.withValues(alpha: 0.72),
                  fontSize: 12,
                  letterSpacing: 1,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                greetingForHour(current.hour, l10n),
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: onBackdrop,
                  fontSize: 25,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                  height: 1.3,
                  shadows: [
                    if (onHero == Brightness.light)
                      Shadow(
                        color: shadowBase.withValues(alpha: 0.28),
                        blurRadius: 10,
                        offset: const Offset(0, 2),
                      ),
                  ],
                ),
              ),
              if (blessing != null) ...[
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    blessing.wish(language),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: onBackdrop.withValues(alpha: 0.92),
                      fontSize: 16,
                      height: 1.72,
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 22),
              if (blessing != null)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: _BlessingCard(
                    palette: palette,
                    l10n: l10n,
                    language: language,
                    year: current.year,
                    dayNumber: dayNumber,
                    blessing: blessing,
                  ),
                ),
              const SizedBox(height: 14),
              _CountdownPill(
                palette: palette,
                text: l10n.splashCountdown(_daysToNewYear(current)),
              ),
              const SizedBox(height: 24),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: GlassSurface(
                  key: const ValueKey('mine-card'),
                  borderRadius: 17,
                  child: _MineRow(
                    key: const ValueKey('mine-settings'),
                    icon: Icons.settings_outlined,
                    iconColor: palette.accent,
                    title: l10n.settings,
                    subtitle: l10n.settingsSheetHint,
                    onTap: () => Scaffold.of(context).openEndDrawer(),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

int _dayOfYear(DateTime now) =>
    DateTime.utc(
      now.year,
      now.month,
      now.day,
    ).difference(DateTime.utc(now.year, 1, 1)).inDays +
    1;

int _daysToNewYear(DateTime now) => DateTime.utc(
  now.year + 1,
  1,
  1,
).difference(DateTime.utc(now.year, now.month, now.day)).inDays;

const List<String> _zhWeekdays = [
  '星期一',
  '星期二',
  '星期三',
  '星期四',
  '星期五',
  '星期六',
  '星期日',
];
const List<String> _enWeekdays = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];
const List<String> _enMonths = [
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
const List<String> _zhLunarMonths = [
  '正月',
  '二月',
  '三月',
  '四月',
  '五月',
  '六月',
  '七月',
  '八月',
  '九月',
  '十月',
  '冬月',
  '腊月',
];

String _zhLunarDay(int day) {
  const digits = ['', '一', '二', '三', '四', '五', '六', '七', '八', '九', '十'];
  if (day <= 10) return '初${digits[day]}';
  if (day < 20) return '十${digits[day - 10]}';
  if (day == 20) return '二十';
  if (day < 30) return '廿${digits[day - 20]}';
  return '三十';
}

String _dateLine(DateTime now, AppLocalizations l10n, bool english) {
  final date = english
      ? '${_enMonths[now.month - 1]} ${now.day}'
      : '${now.month}月${now.day}日';
  final weekday = (english ? _enWeekdays : _zhWeekdays)[now.weekday - 1];
  final lunar = lunarDateFor(now);
  if (lunar == null) return l10n.splashDate(date, weekday);
  final lunarLabel = english
      ? '${lunar.isLeapMonth ? 'leap ' : ''}month ${lunar.month}, day ${lunar.day}'
      : '${lunar.isLeapMonth ? '闰' : ''}${_zhLunarMonths[lunar.month - 1]}${_zhLunarDay(lunar.day)}';
  return l10n.splashDateLunar(date, lunarLabel, weekday);
}

class _BlessingCard extends StatelessWidget {
  const _BlessingCard({
    required this.palette,
    required this.l10n,
    required this.language,
    required this.year,
    required this.dayNumber,
    required this.blessing,
  });

  final AppPalette palette;
  final AppLocalizations l10n;
  final String language;
  final int year;
  final int dayNumber;
  final SplashBlessing blessing;

  @override
  Widget build(BuildContext context) {
    final chipFill = palette.accent.withValues(
      alpha: palette.isDark ? 0.24 : 0.16,
    );
    final chipBorder = palette.accent.withValues(
      alpha: palette.isDark ? 0.46 : 0.40,
    );
    final chipText = Color.lerp(palette.accent, palette.text, 0.35)!;
    return GlassSurface(
      key: const ValueKey('mine-blessing'),
      borderRadius: 20,
      padding: const EdgeInsets.fromLTRB(16, 15, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.splashBlessingLabel,
                  style: TextStyle(
                    color: palette.textSecondary,
                    fontSize: 11,
                    letterSpacing: 2,
                    height: 1.2,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: chipFill,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: chipBorder),
                ),
                child: Text(
                  l10n.splashDayPill(dayNumber, year),
                  style: TextStyle(
                    color: chipText,
                    fontSize: 10.5,
                    letterSpacing: 0.4,
                    height: 1.2,
                  ),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              '“${blessing.quote(language)}”',
              style: TextStyle(
                color: palette.text,
                fontSize: 16,
                height: 1.75,
                letterSpacing: 0.4,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              '— ${blessing.from(language)}',
              textAlign: TextAlign.right,
              style: TextStyle(
                color: palette.mutedText,
                fontSize: 11,
                height: 1.2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CountdownPill extends StatelessWidget {
  const _CountdownPill({required this.palette, required this.text});

  final AppPalette palette;
  final String text;

  @override
  Widget build(BuildContext context) {
    final onBackdrop = palette.onBackdrop;
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: onBackdrop.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: onBackdrop.withValues(alpha: 0.12)),
        ),
        child: Text(
          text,
          style: TextStyle(
            color: onBackdrop.withValues(alpha: 0.62),
            fontSize: 11.5,
            letterSpacing: 0.6,
            height: 1.2,
          ),
        ),
      ),
    );
  }
}

/// 从右侧滑出的设置抽屉，容纳语言、主题与退出。
class MineSettingsDrawer extends StatelessWidget {
  const MineSettingsDrawer({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context);
    final palette = AppPalette.of(context);
    final themeProvider = context.watch<ThemeProvider>();
    final topFill = Color.lerp(
      palette.surface,
      Colors.white,
      palette.isDark ? 0.08 : 0.30,
    )!.withValues(alpha: palette.isDark ? 0.88 : 0.92);
    final bodyFill = palette.surface.withValues(
      alpha: palette.isDark ? 0.90 : 0.94,
    );
    return Drawer(
      key: const ValueKey('mine-settings-drawer'),
      width: 300,
      elevation: 0,
      backgroundColor: Colors.transparent,
      shape: const RoundedRectangleBorder(),
      child: ClipRRect(
        borderRadius: const BorderRadius.horizontal(left: Radius.circular(22)),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [topFill, bodyFill],
              ),
              border: Border(left: BorderSide(color: palette.glassBorder)),
            ),
            child: Material(
              type: MaterialType.transparency,
              child: SafeArea(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 18, 16, 20),
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 0, 4, 14),
                      child: Text(
                        l10n.settings,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.2,
                          color: palette.text,
                        ),
                      ),
                    ),
                    GlassSurface(
                      borderRadius: 17,
                      blur: 0,
                      child: Column(
                        children: [
                          _MineRow(
                            key: const ValueKey('mine-language'),
                            icon: Icons.language,
                            iconColor: palette.accent,
                            title: l10n.language,
                            subtitle: locale.languageCode == 'zh'
                                ? l10n.chinese
                                : l10n.english,
                            onTap: () => _pickLanguage(context),
                          ),
                          _MineDivider(palette: palette),
                          _MineRow(
                            key: const ValueKey('settings-theme-entry'),
                            icon: Icons.palette_outlined,
                            iconColor: palette.accent,
                            title: l10n.theme,
                            subtitle: _themeSummary(
                              themeProvider,
                              l10n,
                              locale.languageCode,
                            ),
                            onTap: () => _pickTheme(context),
                          ),
                          _MineDivider(palette: palette),
                          _MineRow(
                            key: const ValueKey('mine-exit'),
                            icon: Icons.logout,
                            iconColor: palette.danger,
                            title: l10n.exitApp,
                            onTap: () => _confirmExit(context),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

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

  BuildContext _dismissDrawer(BuildContext context) {
    final scaffold = Scaffold.maybeOf(context);
    scaffold?.closeEndDrawer();
    return scaffold?.context ?? context;
  }

  Future<void> _pickLanguage(BuildContext context) async {
    final listener = Provider.of<LanguageProvider>(context, listen: false);
    final host = _dismissDrawer(context);
    final selected = await showModalBottomSheet<Locale>(
      context: host,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.42),
      builder: (_) => const _LanguageSheet(),
    );
    if (selected == null || !host.mounted) return;
    await listener.changeLanguage(selected);
    final l10n = await AppLocalizations.delegate.load(selected);
    if (!host.mounted) return;
    final name = selected.languageCode == 'en' ? 'English' : '中文';
    AppToast.show(host, l10n.languageSwitched(name));
  }

  Future<void> _pickTheme(BuildContext context) {
    final host = _dismissDrawer(context);
    return showModalBottomSheet<void>(
      context: host,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.42),
      builder: (_) => const ThemeSettingsSheet(),
    );
  }

  Future<void> _confirmExit(BuildContext context) async {
    final host = _dismissDrawer(context);
    final confirmed = await showModalBottomSheet<bool>(
      context: host,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.42),
      builder: (sheetContext) {
        final l10n = AppLocalizations.of(sheetContext);
        return SheetFrame(
          title: l10n.exitApp,
          description: l10n.exitQuestion,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
            child: Row(
              children: [
                Expanded(
                  child: _SheetButton(
                    key: const ValueKey('exit-cancel'),
                    label: l10n.cancel,
                    onTap: () => Navigator.pop(sheetContext, false),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _SheetButton(
                    key: const ValueKey('exit-confirm'),
                    label: l10n.confirmExit,
                    danger: true,
                    onTap: () => Navigator.pop(sheetContext, true),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (confirmed == true) exit(0);
  }
}

class _MineRow extends StatelessWidget {
  const _MineRow({
    super.key,
    required this.icon,
    required this.iconColor,
    required this.title,
    this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return InkWell(
      onTap: onTap,
      splashColor: palette.text.withValues(alpha: 0.06),
      highlightColor: palette.text.withValues(alpha: 0.04),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 64),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 14, 10),
          child: Row(
            children: [
              SizedBox(
                width: 26,
                child: Icon(icon, size: 22, color: iconColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.2,
                        height: 1.35,
                        color: palette.text,
                      ),
                    ),
                    if (subtitle != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          subtitle!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            letterSpacing: 0.2,
                            color: palette.mutedText,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(Icons.chevron_right, size: 18, color: palette.mutedText),
            ],
          ),
        ),
      ),
    );
  }
}

class _MineDivider extends StatelessWidget {
  const _MineDivider({required this.palette});

  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 56),
      child: SizedBox(
        height: 1,
        child: ColoredBox(color: palette.text.withValues(alpha: 0.09)),
      ),
    );
  }
}

class _LanguageSheet extends StatelessWidget {
  const _LanguageSheet();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context);
    return SheetFrame(
      title: l10n.language,
      description: l10n.languageSheetDesc,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _LanguageOption(
              key: const ValueKey('language-option-zh'),
              name: '中文',
              meta: l10n.languageZhMeta,
              selected: locale.languageCode == 'zh',
              onTap: () => Navigator.pop(context, const Locale('zh')),
            ),
            const SizedBox(height: 8),
            _LanguageOption(
              key: const ValueKey('language-option-en'),
              name: 'English',
              meta: 'EN',
              selected: locale.languageCode == 'en',
              onTap: () => Navigator.pop(context, const Locale('en')),
            ),
          ],
        ),
      ),
    );
  }
}

class _LanguageOption extends StatelessWidget {
  const _LanguageOption({
    super.key,
    required this.name,
    required this.meta,
    required this.selected,
    required this.onTap,
  });

  final String name;
  final String meta;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final background = palette.isDark
        ? Color.lerp(palette.surface, Colors.white, 0.06)!
        : palette.bg;
    final borderColor = selected
        ? palette.accent
        : palette.text.withValues(alpha: palette.isDark ? 0.12 : 0.10);
    return Material(
      color: background,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: borderColor, width: selected ? 1.5 : 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    name,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: palette.text,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  meta,
                  style: TextStyle(fontSize: 12, color: palette.mutedText),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 18,
                  height: 18,
                  child: selected
                      ? Icon(Icons.check, size: 18, color: palette.accent)
                      : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SheetButton extends StatelessWidget {
  const _SheetButton({
    super.key,
    required this.label,
    required this.onTap,
    this.danger = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final background = danger
        ? palette.solidDanger
        : palette.isDark
        ? Color.lerp(palette.surface, Colors.white, 0.06)!
        : palette.bg;
    final borderColor = danger
        ? palette.solidDanger
        : palette.text.withValues(alpha: 0.14);
    return Material(
      color: background,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: danger ? Colors.white : palette.textSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
