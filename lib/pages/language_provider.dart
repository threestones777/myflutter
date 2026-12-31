import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LanguageProvider extends ChangeNotifier {
  LanguageProvider(this._preferences)
    : _locale = _preferences?.getString(_preferenceKey) == 'en'
          ? const Locale('en')
          : const Locale('zh');

  static const _preferenceKey = 'languageCode';
  final SharedPreferences? _preferences;
  Locale _locale;

  Locale get locale => _locale;

  /// 从备份恢复语言并同步内存状态。
  Future<void> restore(String languageCode) async {
    final next = languageCode == 'en'
        ? const Locale('en')
        : const Locale('zh');
    if (_locale == next) return;
    _locale = next;
    notifyListeners();
    try {
      await _preferences?.setString(_preferenceKey, next.languageCode);
    } on Exception catch (error) {
      debugPrint('Could not restore the selected language: $error');
    }
  }

  Future<void> changeLanguage(Locale value) async {
    if (_locale == value ||
        (value.languageCode != 'en' && value.languageCode != 'zh')) {
      return;
    }
    _locale = value;
    notifyListeners();
    try {
      await _preferences?.setString(_preferenceKey, value.languageCode);
    } on Exception catch (error) {
      debugPrint('Could not save the selected language: $error');
    }
  }
}
