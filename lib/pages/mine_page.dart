import 'dart:async';
import 'dart:io';
import 'dart:typed_data' show BytesBuilder;
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:intaroado/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../services/app_theme.dart';
import '../services/backup_cipher.dart';
import '../services/backup_service.dart';
import '../services/cloud_backup_service.dart';
import '../services/greeting.dart';
import '../services/lunar_calendar.dart';
import '../services/notes_store.dart';
import '../services/ride_shortcut.dart';
import '../services/splash_blessings.dart';
import '../widgets/app_toast.dart';
import '../widgets/glass.dart';
import '../widgets/hexagon_image.dart';
import '../widgets/mobile_data_card.dart';
import '../widgets/ride_shortcuts_card.dart';
import '../widgets/sheet_frame.dart';
import 'backup_security.dart';
import 'language_provider.dart';
import 'quick_notes.dart';
import 'theme_provider.dart';
import 'theme_settings.dart';

class MinePage extends StatefulWidget {
  const MinePage({super.key, this.now, this.notesStore});

  final NotesStore? notesStore;

  /// 固定时间用于测试；为空时使用当前时间。
  final DateTime? now;

  @override
  State<MinePage> createState() => _MinePageState();
}

class _MinePageState extends State<MinePage> {
  late final AppLifecycleListener _lifecycle;
  Timer? _midnight;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: _refreshDate,
      onPause: () => _midnight?.cancel(),
    );
    _scheduleMidnight();
  }

  @override
  void didUpdateWidget(MinePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.now != widget.now) _scheduleMidnight();
  }

  void _scheduleMidnight() {
    _midnight?.cancel();
    if (widget.now != null) return;
    final now = DateTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    _midnight = Timer(tomorrow.difference(now), _refreshDate);
  }

  void _refreshDate() {
    if (widget.now == null) setState(_scheduleMidnight);
  }

  @override
  void dispose() {
    _midnight?.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = AppPalette.of(context);
    final language = Localizations.localeOf(context).languageCode == 'en'
        ? 'en'
        : 'zh';
    final current = widget.now ?? DateTime.now();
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
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: MobileDataCard(
                  key: const ValueKey('mine-mobile-data'),
                  now: current,
                ),
              ),
              if (RideShortcut.isSupported) ...[
                const SizedBox(height: 12),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12),
                  child: RideShortcutsCard(
                    key: ValueKey('mine-ride-shortcuts'),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: QuickNotesCard(
                  key: const ValueKey('mine-quick-notes'),
                  store: widget.notesStore,
                ),
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: GlassSurface(
                  key: const ValueKey('mine-card'),
                  borderRadius: 17,
                  child: _MineRow(
                    key: const ValueKey('mine-settings'),
                    iconTile: false,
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

/// 右侧设置抽屉，备份与恢复在同一抽屉内展开。
class MineSettingsDrawer extends StatefulWidget {
  const MineSettingsDrawer({
    super.key,
    this.backupService,
    this.cloudBackupService,
    this.notesStore,
  });

  /// 可注入自定义备份服务（用于测试）；默认使用平台实现。
  final BackupService? backupService;
  final CloudBackupService? cloudBackupService;
  final NotesStore? notesStore;

  @override
  State<MineSettingsDrawer> createState() => _MineSettingsDrawerState();
}

class _MineSettingsDrawerState extends State<MineSettingsDrawer> {
  BackupRecord? _latestBackup;
  CloudConfig? _cloudConfig;
  LocalHistoryEntry? _backupEntry;
  bool _encryptionEnabled = true;

  late final CloudBackupService _cloud =
      widget.cloudBackupService ?? CloudBackupService();

  late final BackupService _service =
      widget.backupService ??
      BackupService(cloud: _cloud, notesStore: widget.notesStore);

  @override
  void initState() {
    super.initState();
    _refreshSecurity();
    _refreshLatestBackup();
  }

  Future<void> _refreshSecurity() async {
    final enabled = await _service.security.enabled;
    if (mounted) setState(() => _encryptionEnabled = enabled);
  }

  Future<void> _openSecurity() async {
    final security = _service.security;
    final l = AppLocalizations.of(context);
    try {
      final saved = await security.password() != null;
      if (!mounted) return;
      final action = await showBackupSecurity(
        context,
        enabled: _encryptionEnabled,
        remembered: saved,
      );
      if (!mounted || action == null) return;
      switch (action) {
        case BackupSecurityAction.disable:
        case BackupSecurityAction.enable:
          await security.setEnabled(action == BackupSecurityAction.enable);
        case BackupSecurityAction.forget:
          await security.forget();
        case BackupSecurityAction.change:
          final input = await promptBackupPassword(
            context,
            confirm: true,
            changing: true,
          );
          if (input == null) return;
          await security.remember(input.password);
      }
      await _refreshSecurity();
      if (mounted) AppToast.show(context, l.backupSecuritySaved);
    } on Object {
      if (mounted) AppToast.show(context, l.backupKeyFailed);
    }
  }

  Future<void> _refreshCloudConfig() async {
    final storage = _service.storage;
    if (storage is HybridBackupStorage) {
      await storage.refreshCloudConfig();
      _cloudConfig = storage.cloudConfig;
    }
  }

  Future<void> _refreshLatestBackup() async {
    await _refreshCloudConfig();
    final latest = await _service.latestRecord();
    if (!mounted) return;
    setState(() => _latestBackup = latest);
  }

  String _cloudSubtitle(AppLocalizations l10n) {
    final config = _cloudConfig;
    if (config == null || !config.isConfigured) return l10n.cloudNotConfigured;
    final upload = config.autoUpload
        ? l10n.cloudAutoUploadOn
        : l10n.cloudAutoUploadOff;
    return '$upload\n${l10n.cloudConfigured(config.username)}';
  }

  // 使用抽屉所在路由的本地历史，让系统返回键和左上角箭头逐级返回。
  void _showBackups() {
    if (_backupEntry != null) return;
    final entry = LocalHistoryEntry(
      impliesAppBarDismissal: false,
      onRemove: () {
        if (mounted && _backupEntry != null) {
          setState(() => _backupEntry = null);
        }
      },
    );
    ModalRoute.of(context)!.addLocalHistoryEntry(entry);
    setState(() => _backupEntry = entry);
  }

  @override
  void dispose() {
    final entry = _backupEntry;
    _backupEntry = null;
    entry?.remove();
    super.dispose();
  }

  String _latestLabel(AppLocalizations l) => _latestBackup == null
      ? l.backupNoRecords
      : l.backupLatestRecord(_latestBackup!.label);

  Widget _settingsMenu(AppLocalizations l, AppPalette p) {
    final language = Localizations.localeOf(context).languageCode;
    final theme = context.watch<ThemeProvider>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GlassSurface(
          borderRadius: 18,
          blur: 0,
          child: Column(
            children: [
              _MineRow(
                key: const ValueKey('mine-language'),
                icon: Icons.language,
                iconColor: p.accent,
                title: l.language,
                subtitle: language == 'zh' ? l.chinese : l.english,
                onTap: () => _pickLanguage(context),
              ),
              _MineDivider(palette: p),
              _MineRow(
                key: const ValueKey('settings-theme-entry'),
                icon: Icons.palette_outlined,
                iconColor: p.accent,
                title: l.theme,
                subtitle: _themeSummary(theme, l, language),
                subtitleMaxLines: 2,
                onTap: () => _pickTheme(context),
              ),
              _MineDivider(palette: p),
              _MineRow(
                key: const ValueKey('settings-backup-entry'),
                icon: Icons.settings_backup_restore_rounded,
                iconColor: p.accent,
                title: l.backupMenuTitle,
                subtitle: _latestLabel(l),
                subtitleMaxLines: 2,
                onTap: _showBackups,
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        GlassSurface(
          borderRadius: 16,
          blur: 0,
          shadow: false,
          child: TextButton.icon(
            key: const ValueKey('mine-exit'),
            onPressed: () => _confirmExit(context),
            style: TextButton.styleFrom(
              foregroundColor: p.danger,
              minimumSize: const Size.fromHeight(52),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            icon: const Icon(Icons.logout_rounded, size: 19),
            label: Text(
              l.exitApp,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
          ),
        ),
      ],
    );
  }

  Widget _backupMenu(AppLocalizations l, AppPalette p) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GlassSurface(
          blur: 0,
          borderRadius: 18,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.history_rounded, color: p.accent, size: 21),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _latestLabel(l),
                      style: TextStyle(
                        fontSize: 14,
                        color: p.text,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _BackupActions(
                onExport: () => _export(context),
                onImport: () => _import(context),
              ),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.folder_open_rounded, size: 17, color: p.mutedText),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _encryptionEnabled
                          ? l.backupExportHint
                          : l.backupPlainHint,
                      style: TextStyle(
                        color: p.textSecondary,
                        height: 1.5,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        GlassSurface(
          borderRadius: 18,
          blur: 0,
          child: Column(
            children: [
              _MineRow(
                key: const ValueKey('settings-security-entry'),
                icon: _encryptionEnabled
                    ? Icons.lock_outline
                    : Icons.lock_open_outlined,
                iconColor: _encryptionEnabled ? p.accent : p.warning,
                title: l.backupSecurityTitle,
                subtitle: _encryptionEnabled
                    ? l.backupProtectionOn
                    : l.backupProtectionOff,
                subtitleMaxLines: 2,
                onTap: _openSecurity,
              ),
              _MineDivider(palette: p),
              _MineRow(
                key: const ValueKey('settings-cloud-entry'),
                icon: Icons.cloud_outlined,
                iconColor: p.accent,
                title: l.cloudSync,
                subtitle: _cloudSubtitle(l),
                subtitleMaxLines: 2,
                onTap: () => _openCloudSettings(context),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _drawerPage(AppPalette palette) {
    final l = AppLocalizations.of(context);
    final inBackups = _backupEntry != null;
    return Column(
      key: ValueKey(inBackups),
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(inBackups ? 4 : 20, 10, 8, 10),
          child: Row(
            children: [
              if (inBackups)
                BackButton(
                  key: const ValueKey('backup-drawer-back'),
                  color: palette.text,
                  onPressed: () => _backupEntry?.remove(),
                ),
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    inBackups ? l.backupMenuTitle : l.settings,
                    style: TextStyle(
                      fontSize:
                          inBackups && MediaQuery.sizeOf(context).width < 360
                          ? 18
                          : 21,
                      fontWeight: FontWeight.w700,
                      color: palette.text,
                    ),
                  ),
                ),
              ),
              CloseButton(
                key: const ValueKey('settings-drawer-close'),
                color: palette.textSecondary,
                onPressed: Scaffold.of(context).closeEndDrawer,
              ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 24),
            child: inBackups
                ? _backupMenu(l, palette)
                : _settingsMenu(l, palette),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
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
      width: (MediaQuery.sizeOf(context).width - 44).clamp(0.0, 324.0),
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
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, animation) {
                    final dx = child.key == const ValueKey(true) ? 0.16 : -0.16;
                    return FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                        position: Tween(
                          begin: Offset(dx, 0),
                          end: Offset.zero,
                        ).animate(animation),
                        child: child,
                      ),
                    );
                  },
                  child: _drawerPage(palette),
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
    return provider.mode == ThemeMode.dark
        ? '${l10n.themeNight} · $night'
        : '${l10n.themeDay} · $day';
  }

  BuildContext _dismissDrawer(BuildContext context) {
    final scaffold = Scaffold.maybeOf(context);
    scaffold?.closeEndDrawer();
    return scaffold?.context ?? context;
  }

  String _backupError(Object error, AppLocalizations l10n) {
    if (error is BackupTooLarge) return l10n.backupTooLarge;
    if (error is FormatException) return l10n.backupRejected;
    if (error is BackupPasswordRequired) return l10n.backupSecurityRequired;
    if (error is PlatformException) {
      if (error.code == 'permission_denied') {
        return l10n.backupStorageUnavailable;
      }
      return error.code;
    }
    return '$error';
  }

  Future<BackupPasswordInput?> _exportKey(BuildContext host) async {
    final password = await _service.security.password();
    if (!host.mounted) return null;
    if (password != null) {
      return BackupPasswordInput(password: password, remember: false);
    }
    return promptBackupPassword(host, confirm: true, remember: true);
  }

  // 只有完成加密或成功恢复之后才更新本机记忆。旧密码输错不会覆盖当前密码。
  Future<bool> _remember(BackupPasswordInput? input) async {
    if (input == null || !input.remember) return true;
    try {
      await _service.security.remember(input.password);
      return true;
    } on Object {
      return false;
    }
  }

  Future<void> _export(BuildContext context) =>
      _writeBackup(_dismissDrawer(context));

  Future<void> _writeBackup(
    BuildContext host, {
    BackupRecord? convert,
    Uint8List? source,
    bool sync = false,
  }) async {
    final l10n = AppLocalizations.of(host);
    try {
      final encrypt = convert != null || await _service.security.enabled;
      if (!host.mounted) return;
      final input = encrypt ? await _exportKey(host) : null;
      if (!host.mounted || (encrypt && input == null)) return;
      AppToast.show(
        host,
        convert != null ? l10n.backupConverting : l10n.backupExporting,
      );
      await _refreshCloudConfig();
      final record = convert == null
          ? await _service.exportBackup(password: input?.password)
          : await _service.encryptCopy(
              convert,
              password: input!.password,
              source: source,
            );
      final remembered = await _remember(input);
      final storage = _service.storage;
      final autoUpload =
          storage is HybridBackupStorage &&
          storage.cloudEnabled &&
          storage.cloudConfig!.autoUpload;
      var uploadFailed =
          storage is HybridBackupStorage && storage.lastUploadError != null;
      if (sync && !autoUpload) {
        try {
          await _cloud.upload(
            _cloudConfig!,
            record.name,
            await storage.read(record),
          );
        } on Object {
          uploadFailed = true;
        }
      }
      await _refreshLatestBackup();
      if (!host.mounted) return;
      if (!remembered) {
        AppToast.show(host, l10n.backupKeyNotSaved);
      } else if (uploadFailed) {
        AppToast.show(host, l10n.cloudUploadFailed);
      } else if (convert != null) {
        AppToast.show(
          host,
          sync || autoUpload ? l10n.backupSyncedCopy : l10n.backupConverted,
        );
      } else if (autoUpload && record.isEncrypted) {
        AppToast.show(host, l10n.cloudExportedAndUploaded);
      } else if (autoUpload) {
        AppToast.show(host, l10n.backupEncryptedOnly);
      } else {
        AppToast.show(host, l10n.backupExportSuccess(record.name));
      }
    } on Object catch (error) {
      if (!host.mounted) return;
      final detail =
          error is FormatException && _service.notesStore.unreadableCount > 0
          ? l10n.notesUnreadable
          : _backupError(error, l10n);
      AppToast.show(host, l10n.backupExportFailed(detail));
    }
  }

  Future<void> _import(BuildContext context) async {
    final host = _dismissDrawer(context);
    final l10n = AppLocalizations.of(host);
    try {
      await _chooseBackup(host, l10n);
    } on Object catch (error) {
      if (!host.mounted) return;
      AppToast.show(host, l10n.backupImportFailed(_backupError(error, l10n)));
    }
  }

  Future<void> _chooseBackup(BuildContext host, AppLocalizations l10n) async {
    final records = <BackupRecord>[];
    try {
      records.addAll(await _service.storage.list());
    } on Object {
      // 重装或迁移后系统可能无法列出旧文件，仍允许用户手动选取。
    }
    records.sort((a, b) => b.name.compareTo(a.name));
    final localNames = <String>{};
    final storage = _service.storage;
    if (storage is HybridBackupStorage) {
      try {
        for (final record in await storage.local.list()) {
          localNames.add(record.name);
        }
      } on Object {
        // 本地不可用时，所有记录均按云端展示。
      }
    } else {
      localNames.addAll(records.map((record) => record.name));
    }
    final cloudNames = records
        .where((record) => !localNames.contains(record.name))
        .map((record) => record.name)
        .toSet();
    if (!host.mounted) return;
    final choice = await showModalBottomSheet<_BackupChoice>(
      context: host,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.42),
      builder: (_) => _BackupRecordsSheet(
        records: records,
        cloudNames: cloudNames,
        onDelete: (record) async {
          await _service.storage.delete(record);
          await _refreshLatestBackup();
        },
      ),
    );
    if (choice == null || !host.mounted) return;
    final BackupRecord selected;
    Uint8List? source;
    if (choice.record != null) {
      selected = choice.record!;
    } else {
      // Android 并不总能为自定义扩展名解析 MIME，选完文件再校验。
      final file = await FilePicker.pickFile(dialogTitle: l10n.backupPickFile);
      if (file == null || !host.mounted) return;
      selected = BackupRecord(name: file.name);
      if (!selected.isEncrypted && !file.name.toLowerCase().endsWith('.json')) {
        throw const FormatException('Unknown file type');
      }
      final builder = BytesBuilder(copy: false);
      await for (final chunk in file.readAsByteStream()) {
        if (builder.length + chunk.length > BackupCipher.maxFileBytes) {
          throw const BackupTooLarge();
        }
        builder.add(chunk);
      }
      source = builder.takeBytes();
    }
    if (!host.mounted) return;
    final action = await showModalBottomSheet<_ImportAction>(
      context: host,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.42),
      builder: (c) => SingleChildScrollView(
        child: SheetFrame(
          title: l10n.backupImport,
          description: l10n.backupRestoreConfirm(selected.label),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _SheetButton(
                        key: const ValueKey('backup-import-cancel'),
                        label: l10n.cancel,
                        onTap: () => Navigator.pop(c),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _SheetButton(
                        key: const ValueKey('backup-import-confirm'),
                        label: l10n.backupConfirm,
                        onTap: () => Navigator.pop(c, _ImportAction.restore),
                      ),
                    ),
                  ],
                ),
                if (!selected.isEncrypted)
                  TextButton.icon(
                    key: const ValueKey('backup-convert'),
                    style: TextButton.styleFrom(
                      foregroundColor: AppPalette.of(c).text,
                    ),
                    onPressed: () => Navigator.pop(c, _ImportAction.convert),
                    icon: const Icon(Icons.lock_outline, size: 17),
                    label: Text(l10n.backupConvert),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    if (action == null || !host.mounted) return;
    if (action == _ImportAction.convert) {
      await _writeBackup(host, convert: selected, source: source);
      return;
    }

    final bytes = source ?? await storage.read(selected);
    if (selected.isEncrypted && !BackupCipher.isEncrypted(bytes)) {
      throw const FormatException('Invalid header');
    }
    var password = selected.isEncrypted
        ? await _service.security.password()
        : null;
    var incorrect = false;
    while (true) {
      if (!host.mounted) return;
      BackupPasswordInput? input;
      if (selected.isEncrypted && password == null) {
        input = await promptBackupPassword(
          host,
          confirm: false,
          incorrect: incorrect,
        );
        if (input == null || !host.mounted) return;
        password = input.password;
      }
      AppToast.show(host, l10n.backupImporting);
      final BackupResult result;
      try {
        result = await _service.restore(
          selected,
          source: bytes,
          password: password,
          themeProvider: host.read<ThemeProvider>(),
          languageProvider: host.read<LanguageProvider>(),
        );
      } on BackupAuthenticationException {
        AppToast.dismiss();
        password = null;
        incorrect = true;
        continue;
      }
      final remembered = await _remember(input);
      await _refreshLatestBackup();
      if (!host.mounted) return;
      final message = result.warnings.contains('lockedNotes')
          ? l10n.notesRestoreProtected
          : result.hasWarnings
          ? l10n.backupPartialWarning
          : result.restoredNotes > 0
          ? l10n.backupNotesRestored
          : l10n.backupImportSuccess(selected.label);
      AppToast.show(host, remembered ? message : l10n.backupKeyNotSaved);
      return;
    }
  }

  Future<void> _openCloudSettings(BuildContext context) async {
    final host = _dismissDrawer(context);
    await _refreshCloudConfig();
    if (!host.mounted) return;
    final result = await showModalBottomSheet<_CloudSettingsResult>(
      context: host,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.42),
      builder: (_) => _CloudSettingsSheet(cloud: _cloud, config: _cloudConfig),
    );
    if (result == null || !host.mounted) return;
    await _refreshLatestBackup();
    if (!host.mounted) return;
    final l10n = AppLocalizations.of(host);
    if (result.action == 'clear') {
      AppToast.show(host, l10n.cloudCleared);
    } else if (result.action == 'sync') {
      await _syncLatestBackupToCloud(host, l10n);
    } else {
      AppToast.show(host, l10n.cloudSaved);
    }
  }

  Future<void> _syncLatestBackupToCloud(
    BuildContext host,
    AppLocalizations l10n,
  ) async {
    final config = _cloudConfig;
    if (config == null || !config.isConfigured) {
      AppToast.show(host, l10n.cloudNotConfigured);
      return;
    }
    AppToast.show(host, l10n.backupExporting);
    try {
      final storage = _service.storage;
      final local = storage is HybridBackupStorage ? storage.local : storage;
      final records = await local.list()
        ..sort((a, b) => b.name.compareTo(a.name));
      if (records.isEmpty) {
        if (!host.mounted) return;
        AppToast.show(host, l10n.cloudNoLocalBackup);
        return;
      }
      final record = records.first;
      final bytes = await local.read(record);
      if (!record.isEncrypted) {
        if (!host.mounted) return;
        AppToast.dismiss();
        final convert = await showDialog<bool>(
          context: host,
          builder: (c) => AlertDialog(
            scrollable: true,
            title: Text(l10n.backupConvert),
            content: Text(l10n.backupConvertUpload),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: Text(l10n.cancel),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(c, true),
                child: Text(l10n.confirm),
              ),
            ],
          ),
        );
        if (convert == true && host.mounted) {
          await _writeBackup(host, convert: record, source: bytes, sync: true);
        }
        return;
      }
      await _cloud.upload(config, record.name, bytes);
      await _refreshLatestBackup();
      if (!host.mounted) return;
      AppToast.show(host, l10n.cloudSynced);
    } on Object catch (error) {
      debugPrint('Could not sync latest backup to cloud: $error');
      if (!host.mounted) return;
      AppToast.show(host, l10n.backupCloudSyncFailed);
    }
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

enum _ImportAction { restore, convert }

class _BackupChoice {
  const _BackupChoice(this.record);
  const _BackupChoice.pickFile() : record = null;
  final BackupRecord? record;
}

class _BackupRecordsSheet extends StatefulWidget {
  const _BackupRecordsSheet({
    required this.records,
    this.cloudNames = const {},
    required this.onDelete,
  });

  final List<BackupRecord> records;
  final Set<String> cloudNames;
  final Future<void> Function(BackupRecord record) onDelete;

  @override
  State<_BackupRecordsSheet> createState() => _BackupRecordsSheetState();
}

class _BackupRecordsSheetState extends State<_BackupRecordsSheet> {
  late final List<BackupRecord> _records = [...widget.records];
  String? _deletingName;

  Future<void> _delete(BackupRecord record) async {
    if (_deletingName != null) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _deletingName = record.name);
    try {
      await widget.onDelete(record);
      if (!mounted) return;
      setState(() {
        _records.removeWhere((item) => item.name == record.name);
        _deletingName = null;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _deletingName = null);
      final message = error is PlatformException ? error.code : '$error';
      AppToast.show(context, l10n.backupDeleteFailed(message));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SheetFrame(
      title: l10n.backupImport,
      description: l10n.backupImportHint,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_records.isEmpty) Text(l10n.backupNoRecords),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: (MediaQuery.sizeOf(context).height * 0.45).clamp(
                  0.0,
                  320.0,
                ),
              ),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: _records.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final record = _records[index];
                  return _BackupRecordOption(
                    key: ValueKey('backup-record-${record.name}'),
                    name: record.name,
                    label: record.label,
                    encrypted: record.isEncrypted,
                    latest: index == 0,
                    cloudOnly: widget.cloudNames.contains(record.name),
                    deleting: _deletingName == record.name,
                    onTap: () => Navigator.pop(context, _BackupChoice(record)),
                    onDelete: () => _delete(record),
                  );
                },
              ),
            ),
            TextButton.icon(
              key: const ValueKey('backup-pick-file'),
              style: TextButton.styleFrom(
                foregroundColor: AppPalette.of(context).text,
              ),
              onPressed: () =>
                  Navigator.pop(context, const _BackupChoice.pickFile()),
              icon: const Icon(Icons.folder_open, size: 18),
              label: Text(l10n.backupPickFile),
            ),
          ],
        ),
      ),
    );
  }
}

class _BackupRecordOption extends StatefulWidget {
  const _BackupRecordOption({
    super.key,
    required this.name,
    required this.label,
    required this.latest,
    required this.encrypted,
    this.cloudOnly = false,
    required this.onTap,
    required this.onDelete,
    this.deleting = false,
  });

  final String name;
  final String label;
  final bool latest;
  final bool encrypted;
  final bool cloudOnly;
  final VoidCallback onTap;
  final VoidCallback onDelete;
  final bool deleting;

  @override
  State<_BackupRecordOption> createState() => _BackupRecordOptionState();
}

class _BackupRecordOptionState extends State<_BackupRecordOption>
    with SingleTickerProviderStateMixin {
  static const double _actionExtent = 64;

  late final AnimationController _controller;
  double _offset = 0;
  double _from = 0;
  double _to = 0;

  @override
  void initState() {
    super.initState();
    _controller =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 160),
        )..addListener(() {
          setState(() {
            _offset =
                _from +
                (_to - _from) *
                    Curves.easeOutCubic.transform(_controller.value);
          });
        });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _animateTo(double target) {
    _from = _offset;
    _to = target;
    _controller.forward(from: 0);
  }

  void _onDragStart(DragStartDetails details) {
    if (widget.deleting) return;
    _controller.stop();
  }

  void _onDragUpdate(DragUpdateDetails details) {
    if (widget.deleting) return;
    final next = (_offset - details.delta.dx).clamp(0.0, _actionExtent);
    if (next == _offset) return;
    setState(() => _offset = next);
  }

  void _onDragEnd(DragEndDetails details) {
    if (widget.deleting) return;
    final velocity = details.velocity.pixelsPerSecond.dx;
    if (velocity < -350) {
      _animateTo(_actionExtent);
      return;
    }
    if (velocity > 350) {
      _animateTo(0);
      return;
    }
    _animateTo(_offset >= _actionExtent / 2 ? _actionExtent : 0);
  }

  void _handleDelete() {
    if (widget.deleting) return;
    _animateTo(_actionExtent);
    widget.onDelete();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = AppPalette.of(context);
    final background = palette.isDark
        ? Color.lerp(palette.surface, Colors.white, 0.06)!
        : palette.bg;
    final borderColor = widget.latest
        ? palette.accent
        : palette.text.withValues(alpha: palette.isDark ? 0.12 : 0.10);
    final card = Material(
      color: background,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: borderColor, width: widget.latest ? 1.5 : 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          if (_offset > 0) {
            _animateTo(0);
          } else {
            widget.onTap();
          }
        },
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                Icon(
                  widget.encrypted
                      ? Icons.lock_outline
                      : Icons.lock_open_outlined,
                  size: 18,
                  color: widget.encrypted ? palette.accent : palette.mutedText,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        widget.label,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: palette.text,
                        ),
                      ),
                      Text(
                        widget.encrypted
                            ? l10n.backupEncrypted
                            : l10n.backupUnencrypted,
                        style: TextStyle(
                          fontSize: 12,
                          color: palette.mutedText,
                        ),
                      ),
                    ],
                  ),
                ),
                if (widget.latest)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Text(
                      l10n.backupLatestBadge,
                      style: TextStyle(fontSize: 12, color: palette.accent),
                    ),
                  ),
                if (widget.cloudOnly)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Text(
                      l10n.cloudOnlyBadge,
                      style: TextStyle(fontSize: 12, color: palette.mutedText),
                    ),
                  ),
                Icon(Icons.chevron_right, size: 18, color: palette.mutedText),
              ],
            ),
          ),
        ),
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        return Stack(
          children: [
            Positioned.fill(
              child: Align(
                alignment: Alignment.centerRight,
                child: SizedBox(
                  width: _actionExtent,
                  height: double.infinity,
                  child: Center(
                    child: Semantics(
                      label: l10n.backupDelete,
                      button: true,
                      child: Material(
                        color: palette.dangerTint,
                        shape: const CircleBorder(),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          key: ValueKey('backup-delete-${widget.name}'),
                          onTap: widget.deleting ? null : _handleDelete,
                          child: SizedBox(
                            width: 44,
                            height: 44,
                            child: widget.deleting
                                ? Padding(
                                    padding: const EdgeInsets.all(13),
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: palette.danger,
                                    ),
                                  )
                                : Icon(
                                    Icons.delete_outline,
                                    size: 22,
                                    color: palette.danger,
                                  ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.only(right: _offset),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragStart: _onDragStart,
                onHorizontalDragUpdate: _onDragUpdate,
                onHorizontalDragEnd: _onDragEnd,
                child: card,
              ),
            ),
          ],
        );
      },
    );
  }
}

class _BackupActions extends StatelessWidget {
  const _BackupActions({required this.onExport, required this.onImport});

  final VoidCallback onExport;
  final VoidCallback onImport;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final p = AppPalette.of(context);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(13),
    );
    final exportButton = FilledButton.icon(
      key: const ValueKey('settings-export-entry'),
      style: FilledButton.styleFrom(
        backgroundColor: p.isDark ? p.accent : p.main,
        foregroundColor: p.isDark ? p.onAccent : p.onMain,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        minimumSize: const Size(0, 48),
        shape: shape,
      ),
      onPressed: onExport,
      icon: const Icon(Icons.save_alt_rounded, size: 20),
      label: Text(l.backupExport),
    );
    final importButton = OutlinedButton.icon(
      key: const ValueKey('settings-import-entry'),
      style: OutlinedButton.styleFrom(
        foregroundColor: p.text,
        side: BorderSide(color: p.outline),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        minimumSize: const Size(0, 48),
        shape: shape,
      ),
      onPressed: onImport,
      icon: const Icon(Icons.restore_rounded, size: 20),
      label: Text(l.backupImport),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final fontSize = MediaQuery.textScalerOf(context).scale(14);
        if (constraints.maxWidth < 110 + fontSize * 7) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [exportButton, const SizedBox(height: 10), importButton],
          );
        }
        return Row(
          children: [
            Expanded(child: exportButton),
            const SizedBox(width: 10),
            Expanded(child: importButton),
          ],
        );
      },
    );
  }
}

class _MineRow extends StatelessWidget {
  const _MineRow({
    super.key,
    required this.icon,
    required this.iconColor,
    required this.title,
    this.subtitle,
    this.subtitleMaxLines = 1,
    this.iconTile = true,
    required this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String? subtitle;
  final int subtitleMaxLines;
  final bool iconTile;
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
              if (iconTile)
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: iconColor.withValues(
                      alpha: palette.isDark ? 0.16 : 0.09,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, size: 20, color: iconColor),
                )
              else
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
                          maxLines: subtitleMaxLines,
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
      padding: const EdgeInsets.only(left: 64, right: 16),
      child: SizedBox(
        width: double.infinity,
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

class _CloudSettingsResult {
  const _CloudSettingsResult(this.action);

  final String action;
}

class _CloudSettingsSheet extends StatefulWidget {
  const _CloudSettingsSheet({required this.cloud, required this.config});

  final CloudBackupService cloud;
  final CloudConfig? config;

  @override
  State<_CloudSettingsSheet> createState() => _CloudSettingsSheetState();
}

class _CloudSettingsSheetState extends State<_CloudSettingsSheet> {
  late final TextEditingController _serverController;
  late final TextEditingController _dirController;
  late final TextEditingController _userController;
  late final TextEditingController _passwordController;
  late bool _autoUpload;
  bool _testing = false;

  @override
  void initState() {
    super.initState();
    final config = widget.config;
    _serverController = TextEditingController(
      text: config?.serverUrl ?? CloudBackupService.defaultServerUrl,
    );
    _dirController = TextEditingController(
      text: config?.remoteDir ?? CloudBackupService.defaultRemoteDir,
    );
    _userController = TextEditingController(text: config?.username ?? '');
    _passwordController = TextEditingController();
    _autoUpload = config?.autoUpload ?? true;
  }

  @override
  void dispose() {
    _serverController.dispose();
    _dirController.dispose();
    _userController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  CloudConfig? _buildConfig() {
    final l10n = AppLocalizations.of(context);
    final password = _passwordController.text.trim();
    final existing = widget.config;
    final effectivePassword = password.isEmpty && existing != null
        ? existing.appPassword
        : password;
    if (_userController.text.trim().isEmpty ||
        effectivePassword.isEmpty ||
        _serverController.text.trim().isEmpty) {
      AppToast.show(context, l10n.cloudRequiredFields);
      return null;
    }
    return CloudConfig(
      serverUrl: _serverController.text.trim(),
      username: _userController.text.trim(),
      appPassword: effectivePassword,
      remoteDir: _dirController.text.trim().isEmpty
          ? CloudBackupService.defaultRemoteDir
          : _dirController.text.trim(),
      autoUpload: _autoUpload,
    );
  }

  Future<void> _test() async {
    final config = _buildConfig();
    if (config == null) return;
    setState(() => _testing = true);
    final l10n = AppLocalizations.of(context);
    final ok = await widget.cloud.testConnection(config);
    if (!mounted) return;
    setState(() => _testing = false);
    AppToast.show(context, ok ? l10n.cloudTestOk : l10n.cloudTestFailed);
  }

  Future<void> _save() async {
    final config = _buildConfig();
    if (config == null) return;
    await widget.cloud.saveConfig(
      serverUrl: config.serverUrl,
      username: config.username,
      appPassword: config.appPassword,
      remoteDir: config.remoteDir,
      autoUpload: config.autoUpload,
    );
    if (!mounted) return;
    Navigator.pop(context, const _CloudSettingsResult('save'));
  }

  Future<void> _syncNow() async {
    final config = _buildConfig();
    if (config == null) return;
    await widget.cloud.saveConfig(
      serverUrl: config.serverUrl,
      username: config.username,
      appPassword: config.appPassword,
      remoteDir: config.remoteDir,
      autoUpload: config.autoUpload,
    );
    if (!mounted) return;
    Navigator.pop(context, const _CloudSettingsResult('sync'));
  }

  Future<void> _clear() async {
    await widget.cloud.clearConfig();
    if (!mounted) return;
    Navigator.pop(context, const _CloudSettingsResult('clear'));
  }

  Widget _field({
    required BuildContext context,
    required String label,
    required TextEditingController controller,
    String? hint,
    bool obscureText = false,
  }) {
    final palette = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              label,
              style: TextStyle(fontSize: 12.5, color: palette.mutedText),
            ),
          ),
          TextField(
            key: ValueKey('cloud-field-$label'),
            controller: controller,
            obscureText: obscureText,
            autocorrect: false,
            enableSuggestions: false,
            style: TextStyle(fontSize: 14, color: palette.text),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: TextStyle(fontSize: 13, color: palette.mutedText),
              filled: true,
              fillColor: palette.isDark
                  ? Color.lerp(palette.surface, Colors.white, 0.06)
                  : palette.bg,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: palette.hairline),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: palette.hairline),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: palette.accent),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = AppPalette.of(context);
    return SingleChildScrollView(
      child: SheetFrame(
        title: l10n.cloudSync,
        description: l10n.cloudPrivacyNote,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _field(
                context: context,
                label: l10n.cloudServerLabel,
                controller: _serverController,
              ),
              _field(
                context: context,
                label: l10n.cloudDirLabel,
                controller: _dirController,
              ),
              _field(
                context: context,
                label: l10n.cloudUserLabel,
                controller: _userController,
              ),
              _field(
                context: context,
                label: l10n.cloudPasswordLabel,
                controller: _passwordController,
                obscureText: true,
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  l10n.cloudPasswordHint,
                  style: TextStyle(fontSize: 11.5, color: palette.mutedText),
                ),
              ),
              InkWell(
                key: const ValueKey('cloud-auto-upload'),
                onTap: () => setState(() => _autoUpload = !_autoUpload),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.cloudAutoUpload,
                          style: TextStyle(fontSize: 14, color: palette.text),
                        ),
                      ),
                      Icon(
                        _autoUpload
                            ? Icons.check_box
                            : Icons.check_box_outline_blank,
                        size: 20,
                        color: palette.accent,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _SheetButton(
                      key: const ValueKey('cloud-test'),
                      label: _testing ? l10n.cloudTesting : l10n.cloudTest,
                      onTap: _testing ? () {} : _test,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _SheetButton(
                      key: const ValueKey('cloud-save'),
                      label: l10n.cloudSave,
                      onTap: _save,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              _SheetButton(
                key: const ValueKey('cloud-sync-now'),
                label: l10n.cloudSyncNow,
                onTap: _syncNow,
              ),
              if (widget.config != null) ...[
                const SizedBox(height: 8),
                _SheetButton(
                  key: const ValueKey('cloud-clear'),
                  label: l10n.cloudClear,
                  danger: true,
                  onTap: _clear,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
