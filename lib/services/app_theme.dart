import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// InTaroAdo theme palette. The seven colors come from the design spec
/// (主题色.pdf): mainColor, bgColor, surfaceColor, linkColor, accentColor,
/// onMainColor and textColor. Everything else is derived from those.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.id,
    required this.nameZh,
    required this.nameEn,
    required this.brightness,
    required this.main,
    required this.bg,
    required this.surface,
    required this.link,
    required this.accent,
    required this.onMain,
    required this.text,
  });

  final String id;
  final String nameZh;
  final String nameEn;
  final Brightness brightness;
  final Color main;
  final Color bg;
  final Color surface;
  final Color link;
  final Color accent;
  final Color onMain;
  final Color text;

  bool get isDark => brightness == Brightness.dark;

  String localizedName(String languageCode) =>
      languageCode == 'en' ? nameEn : nameZh;

  static AppPalette of(BuildContext context) {
    final theme = Theme.of(context);
    final palette = theme.extension<AppPalette>();
    if (palette != null) return palette;
    return theme.brightness == Brightness.dark
        ? AppPalettes.night.first
        : AppPalettes.day.first;
  }

  Color get onAccent => accent.computeLuminance() > 0.45
      ? const Color(0xFF1B1B1B)
      : const Color(0xFFFFFFFF);

  Color get heroStart =>
      Color.lerp(main, const Color(0xFFFFFFFF), isDark ? 0.06 : 0.1)!;

  Color get heroEnd =>
      Color.lerp(main, const Color(0xFF000000), isDark ? 0.12 : 0.16)!;

  /// Light brand-tinted panel (icon tiles, unread badges).
  Color get tint => Color.lerp(surface, main, isDark ? 0.16 : 0.12)!;

  /// Input / inset field fill.
  Color get field => Color.lerp(bg, surface, 0.55)!;

  Color get textSecondary => Color.lerp(text, bg, 0.16)!;

  Color get mutedText => Color.lerp(text, bg, 0.34)!;

  Color get outline => Color.lerp(text, surface, 0.8)!;

  Color get hairline => outline.withValues(alpha: 0.6);

  // Solid fill paired with white foreground (e.g. swipe-to-delete).
  Color get solidDanger => const Color(0xFFB34A42);

  Color get danger =>
      isDark ? const Color(0xFFE08A82) : const Color(0xFFB34A42);

  Color get dangerTint =>
      isDark ? Color.lerp(surface, danger, 0.18)! : const Color(0xFFFBEAEA);

  Color get success =>
      isDark ? const Color(0xFF8CCB94) : const Color(0xFF2E7D4F);

  Color get warning =>
      isDark ? const Color(0xFFE0B25C) : const Color(0xFF9A6A12);

  TextStyle get hintStyle =>
      TextStyle(fontSize: 12, color: textSecondary, height: 1.4);

  Color get _glassBase =>
      Color.lerp(surface, Colors.white, isDark ? 0.04 : 0.42)!;

  /// 叠在 GlassBackdrop 上的前景色：夜晚用 onMain，白天用加深的 main。
  Color get onBackdrop =>
      isDark ? onMain : Color.lerp(main, const Color(0xFF1B1B1B), 0.45)!;

  /// 状态栏图标在 GlassBackdrop 上的明暗。
  Brightness get backdropIconBrightness =>
      isDark ? Brightness.light : Brightness.dark;

  /// 透明标题栏要指定其下方实际绘制的底色。这里只设置顶部状态栏。
  static SystemUiOverlayStyle overlayFor(Color background) {
    final brightness = ThemeData.estimateBrightnessForColor(background);
    return SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarBrightness: brightness,
      statusBarIconBrightness: brightness == Brightness.light
          ? Brightness.dark
          : Brightness.light,
    );
  }

  SystemUiOverlayStyle get backdropOverlay => overlayFor(bg);

  /// 毛玻璃表面的半透明填充色。
  Color get glassFill => _glassBase.withValues(alpha: isDark ? 0.68 : 0.80);

  /// 毛玻璃左上角的高光起点。
  Color get glassHighlight => Color.lerp(
    _glassBase,
    Colors.white,
    isDark ? 0.14 : 0.28,
  )!.withValues(alpha: isDark ? 0.78 : 0.88);

  Color get glassBorder => Color.lerp(
    Colors.white,
    main,
    0.18,
  )!.withValues(alpha: isDark ? 0.20 : 0.58);

  Color get glassShadow => Color.lerp(
    heroEnd,
    Colors.black,
    isDark ? 0.4 : 0.5,
  )!.withValues(alpha: isDark ? 0.36 : 0.24);

  @override
  AppPalette copyWith({
    String? id,
    String? nameZh,
    String? nameEn,
    Brightness? brightness,
    Color? main,
    Color? bg,
    Color? surface,
    Color? link,
    Color? accent,
    Color? onMain,
    Color? text,
  }) {
    return AppPalette(
      id: id ?? this.id,
      nameZh: nameZh ?? this.nameZh,
      nameEn: nameEn ?? this.nameEn,
      brightness: brightness ?? this.brightness,
      main: main ?? this.main,
      bg: bg ?? this.bg,
      surface: surface ?? this.surface,
      link: link ?? this.link,
      accent: accent ?? this.accent,
      onMain: onMain ?? this.onMain,
      text: text ?? this.text,
    );
  }

  @override
  AppPalette lerp(covariant AppPalette? other, double t) {
    if (other == null) return this;
    return AppPalette(
      id: t < 0.5 ? id : other.id,
      nameZh: t < 0.5 ? nameZh : other.nameZh,
      nameEn: t < 0.5 ? nameEn : other.nameEn,
      brightness: t < 0.5 ? brightness : other.brightness,
      main: Color.lerp(main, other.main, t)!,
      bg: Color.lerp(bg, other.bg, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      link: Color.lerp(link, other.link, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      onMain: Color.lerp(onMain, other.onMain, t)!,
      text: Color.lerp(text, other.text, t)!,
    );
  }
}

class AppPalettes {
  static const AppPalette breakfast = AppPalette(
    id: 'breakfast',
    nameZh: '元气早餐',
    nameEn: 'Sunny Breakfast',
    brightness: Brightness.light,
    main: Color(0xFFE8BD45),
    bg: Color(0xFFF3EEE3),
    surface: Color(0xFFEFE3C3),
    link: Color(0xFF516E26),
    accent: Color(0xFFB83819),
    onMain: Color(0xFF191300),
    text: Color(0xFF2E2928),
  );

  static const AppPalette festive = AppPalette(
    id: 'festive',
    nameZh: '大喜临门',
    nameEn: 'Joyful Celebration',
    brightness: Brightness.light,
    main: Color(0xFF780000),
    bg: Color(0xFFFFF9FA),
    surface: Color(0xFFFBE8E8),
    link: Color(0xFF39294E),
    accent: Color(0xFFC10000),
    onMain: Color(0xFFFFFFFF),
    text: Color(0xFF715F6D),
  );

  static const AppPalette sky = AppPalette(
    id: 'sky',
    nameZh: '蓝天白云',
    nameEn: 'Blue Sky',
    brightness: Brightness.light,
    main: Color(0xFF1976D2),
    bg: Color(0xFFFFFFFF),
    surface: Color(0xFFEBF9F9),
    link: Color(0xFF1671C8),
    accent: Color(0xFF83366D),
    onMain: Color(0xFFFFFFFF),
    text: Color(0xFF021727),
  );

  static const AppPalette spring = AppPalette(
    id: 'spring',
    nameZh: '春意盎然',
    nameEn: 'Spring Blossom',
    brightness: Brightness.light,
    main: Color(0xFF558118),
    bg: Color(0xFFFFFFF8),
    surface: Color(0xFFF3F7DE),
    link: Color(0xFF536138),
    accent: Color(0xFFCF2A64),
    onMain: Color(0xFFFFFFFF),
    text: Color(0xFF674C4C),
  );

  static const AppPalette concrete = AppPalette(
    id: 'concrete',
    nameZh: '建筑狂魔',
    nameEn: 'Urban Concrete',
    brightness: Brightness.dark,
    main: Color(0xFF4A4D50),
    bg: Color(0xFF2D2E2E),
    surface: Color(0xFF3A3B3B),
    link: Color(0xFFDEC7B5),
    accent: Color(0xFFDCB256),
    onMain: Color(0xFFFFF4DB),
    text: Color(0xFFBCBDB5),
  );

  static const AppPalette dunhuang = AppPalette(
    id: 'dunhuang',
    nameZh: '敦煌壁画《九色鹿经图》',
    nameEn: 'Dunhuang Mural',
    brightness: Brightness.dark,
    main: Color(0xFF8C3D2E),
    bg: Color(0xFF191414),
    surface: Color(0xFF251E1E),
    link: Color(0xFFD3C3A8),
    accent: Color(0xFF7EB3AF),
    onMain: Color(0xFFF5F0EE),
    text: Color(0xFF9F9489),
  );

  static const AppPalette starry = AppPalette(
    id: 'starry',
    nameZh: '梵高《星空》',
    nameEn: 'Starry Night',
    brightness: Brightness.dark,
    main: Color(0xFF4464BB),
    bg: Color(0xFF1B2132),
    surface: Color(0xFF212C3E),
    link: Color(0xFFADCEDC),
    accent: Color(0xFFF5C880),
    onMain: Color(0xFFFFFEF5),
    text: Color(0xFFC8CCB3),
  );

  static const AppPalette jungle = AppPalette(
    id: 'jungle',
    nameZh: '丛林迷彩',
    nameEn: 'Jungle Camo',
    brightness: Brightness.dark,
    main: Color(0xFF607234),
    bg: Color(0xFF1F231B),
    surface: Color(0xFF333A2C),
    link: Color(0xFFD4C9AB),
    accent: Color(0xFF8AB234),
    onMain: Color(0xFFFFF2D8),
    text: Color(0xFFB6BD7F),
  );

  static const List<AppPalette> day = [breakfast, festive, sky, spring];

  static const List<AppPalette> night = [concrete, dunhuang, starry, jungle];

  static const List<AppPalette> all = [...day, ...night];

  static AppPalette? byId(String? id) {
    if (id == null) return null;
    for (final palette in all) {
      if (palette.id == id) return palette;
    }
    return null;
  }
}

ThemeData buildAppTheme(AppPalette palette, {String? fontFamily}) {
  final scheme =
      ColorScheme.fromSeed(
        seedColor: palette.main,
        brightness: palette.brightness,
        primary: palette.main,
        onPrimary: palette.onMain,
        secondary: palette.accent,
        onSecondary: palette.onAccent,
        surface: palette.surface,
        onSurface: palette.text,
        error: palette.danger,
      ).copyWith(
        outline: palette.outline,
        outlineVariant: palette.outline,
        surfaceContainerHighest: palette.surface,
        onSurfaceVariant: palette.textSecondary,
      );

  return ThemeData(
    fontFamily: fontFamily,
    colorScheme: scheme,
    scaffoldBackgroundColor: palette.bg,
    canvasColor: palette.bg,
    dividerColor: palette.outline,
    iconTheme: IconThemeData(color: palette.text),
    extensions: [palette],
    appBarTheme: AppBarTheme(
      backgroundColor: palette.main,
      foregroundColor: palette.onMain,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
    ),
    bottomNavigationBarTheme: BottomNavigationBarThemeData(
      backgroundColor: palette.main,
      selectedItemColor: palette.onMain,
      unselectedItemColor: palette.onMain.withValues(alpha: 0.62),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: palette.main,
      foregroundColor: palette.onMain,
    ),
    drawerTheme: DrawerThemeData(backgroundColor: palette.surface),
    dialogTheme: DialogThemeData(
      backgroundColor: palette.surface,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: TextStyle(
        fontFamily: fontFamily,
        color: palette.text,
        fontSize: 18,
        fontWeight: FontWeight.w600,
      ),
      contentTextStyle: TextStyle(
        fontFamily: fontFamily,
        color: palette.textSecondary,
        fontSize: 14,
      ),
    ),
    cardTheme: CardThemeData(
      color: palette.surface,
      surfaceTintColor: Colors.transparent,
    ),
  );
}
