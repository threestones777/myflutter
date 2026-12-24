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

  bool get isAuto => _mode == ThemeMode.system;

  static ThemeMode _parseMode(String? value) => switch (value) {
    'light' => ThemeMode.light,
    'dark' => ThemeMode.dark,
    _ => ThemeMode.system,
  };

  static const _legacyDayIds = {'maldives': 'spring'};

  static String _parseId(String? value, List<AppPalette> options) {
    final palette = AppPalettes.byId(_legacyDayIds[value] ?? value);
    if (palette != null && options.contains(palette)) return palette.id;
    return options.first.id;
  }

  Future<void> setMode(ThemeMode value) async {
    if (_mode == value) return;
    _mode = value;
    notifyListeners();
    try {
      await _preferences?.setString(_modeKey, switch (value) {
        ThemeMode.light => 'light',
        ThemeMode.dark => 'dark',
        ThemeMode.system => 'system',
      });
    } on Exception catch (error) {
      debugPrint('Could not save the theme mode: $error');
    }
  }

  Future<void> resetDefaults() async {
    final dayId = AppPalettes.day.first.id;
    final nightId = AppPalettes.night.first.id;
    if (_mode == ThemeMode.system && _dayId == dayId && _nightId == nightId) {
      return;
    }
    _mode = ThemeMode.system;
    _dayId = dayId;
    _nightId = nightId;
    notifyListeners();
    try {
      await _preferences?.setString(_modeKey, 'system');
      await _preferences?.setString(_dayKey, dayId);
      await _preferences?.setString(_nightKey, nightId);
    } on Exception catch (error) {
      debugPrint('Could not reset the theme: $error');
    }
  }

  Future<void> selectDayPalette(String id) async {
    final palette = AppPalettes.byId(id);
    if (palette == null || !AppPalettes.day.contains(palette)) return;
    final changed = _dayId != palette.id || _mode == ThemeMode.dark;
    if (!changed) return;
    _dayId = palette.id;
    if (_mode == ThemeMode.dark) _mode = ThemeMode.light;
    notifyListeners();
    try {
      await _preferences?.setString(_dayKey, palette.id);
      if (_mode == ThemeMode.light) {
        await _preferences?.setString(_modeKey, 'light');
      }
    } on Exception catch (error) {
      debugPrint('Could not save the day theme: $error');
    }
  }

  Future<void> selectNightPalette(String id) async {
    final palette = AppPalettes.byId(id);
    if (palette == null || !AppPalettes.night.contains(palette)) return;
    final changed = _nightId != palette.id || _mode == ThemeMode.light;
    if (!changed) return;
    _nightId = palette.id;
    if (_mode == ThemeMode.light) _mode = ThemeMode.dark;
    notifyListeners();
    try {
      await _preferences?.setString(_nightKey, palette.id);
      if (_mode == ThemeMode.dark) {
        await _preferences?.setString(_modeKey, 'dark');
      }
    } on Exception catch (error) {
      debugPrint('Could not save the night theme: $error');
    }
  }
}
