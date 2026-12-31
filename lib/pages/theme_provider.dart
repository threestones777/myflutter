import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/app_theme.dart';

class ThemeProvider extends ChangeNotifier {
  ThemeProvider(this._preferences)
    : _mode = _parseMode(_preferences?.getString(_modeKey)),
      _dayId = _parseId(_preferences?.getString(_dayKey), AppPalettes.day),
      _nightId = _parseId(
        _preferences?.getString(_nightKey),
        AppPalettes.night,
      );

  static const _modeKey = 'themeMode';
  static const _dayKey = 'dayThemeId';
  static const _nightKey = 'nightThemeId';

  final SharedPreferences? _preferences;
  ThemeMode _mode;
  String _dayId;
  String _nightId;

  ThemeMode get mode => _mode;

  AppPalette get dayPalette =>
      AppPalettes.byId(_dayId) ?? AppPalettes.day.first;

  AppPalette get nightPalette =>
      AppPalettes.byId(_nightId) ?? AppPalettes.night.first;

  static ThemeMode _parseMode(String? value) =>
      value == 'dark' ? ThemeMode.dark : ThemeMode.light;

  static String _modeValue(ThemeMode mode) =>
      mode == ThemeMode.dark ? 'dark' : 'light';

  static const _legacyDayIds = {'maldives': 'spring'};

  static String _parseId(String? value, List<AppPalette> options) {
    final palette = AppPalettes.byId(_legacyDayIds[value] ?? value);
    if (palette != null && options.contains(palette)) return palette.id;
    return options.first.id;
  }

  /// 从备份恢复主题设置并同步内存状态。
  Future<void> restore({
    required String mode,
    String? dayThemeId,
    String? nightThemeId,
  }) async {
    _mode = _parseMode(mode);
    _dayId = _parseId(dayThemeId, AppPalettes.day);
    _nightId = _parseId(nightThemeId, AppPalettes.night);
    notifyListeners();
    try {
      await _preferences?.setString(_modeKey, _modeValue(_mode));
      await _preferences?.setString(_dayKey, _dayId);
      await _preferences?.setString(_nightKey, _nightId);
    } on Exception catch (error) {
      debugPrint('Could not restore the theme: $error');
    }
  }

  Future<void> setMode(ThemeMode value) async {
    final next = value == ThemeMode.dark ? ThemeMode.dark : ThemeMode.light;
    if (_mode == next) return;
    _mode = next;
    notifyListeners();
    try {
      await _preferences?.setString(_modeKey, _modeValue(next));
    } on Exception catch (error) {
      debugPrint('Could not save the theme mode: $error');
    }
  }

  Future<void> resetDefaults() async {
    final dayId = AppPalettes.day.first.id;
    final nightId = AppPalettes.night.first.id;
    if (_mode == ThemeMode.light && _dayId == dayId && _nightId == nightId) {
      return;
    }
    _mode = ThemeMode.light;
    _dayId = dayId;
    _nightId = nightId;
    notifyListeners();
    try {
      await _preferences?.setString(_modeKey, 'light');
      await _preferences?.setString(_dayKey, dayId);
      await _preferences?.setString(_nightKey, nightId);
    } on Exception catch (error) {
      debugPrint('Could not reset the theme: $error');
    }
  }

  Future<void> selectDayPalette(String id) async {
    final palette = AppPalettes.byId(id);
    if (palette == null || !AppPalettes.day.contains(palette)) return;
    final changed = _dayId != palette.id || _mode != ThemeMode.light;
    if (!changed) return;
    _dayId = palette.id;
    // 选择白天主题时直接进入白天模式，避免自动模式下系统为深色时看不到切换效果。
    _mode = ThemeMode.light;
    notifyListeners();
    try {
      await _preferences?.setString(_dayKey, palette.id);
      await _preferences?.setString(_modeKey, 'light');
    } on Exception catch (error) {
      debugPrint('Could not save the day theme: $error');
    }
  }

  Future<void> selectNightPalette(String id) async {
    final palette = AppPalettes.byId(id);
    if (palette == null || !AppPalettes.night.contains(palette)) return;
    final changed = _nightId != palette.id || _mode != ThemeMode.dark;
    if (!changed) return;
    _nightId = palette.id;
    // 选择夜晚主题时直接进入夜晚模式，与白天主题行为保持一致。
    _mode = ThemeMode.dark;
    notifyListeners();
    try {
      await _preferences?.setString(_nightKey, palette.id);
      await _preferences?.setString(_modeKey, 'dark');
    } on Exception catch (error) {
      debugPrint('Could not save the night theme: $error');
    }
  }
}
