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
