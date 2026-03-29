import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ThemeController extends ChangeNotifier {
  static const String _themePreferenceKey = 'isDarkMode';

  bool _isDarkMode = false;
  SharedPreferences? _prefs;

  ThemeController() {
    _loadSavedTheme();
  }

  bool get isDarkMode => _isDarkMode;

  ThemeMode get themeMode => _isDarkMode ? ThemeMode.dark : ThemeMode.light;

  Future<void> toggleTheme() async {
    _isDarkMode = !_isDarkMode;
    notifyListeners();
    await _saveThemePreference();
  }

  Future<void> _loadSavedTheme() async {
    try {
      _prefs ??= await SharedPreferences.getInstance();
      _isDarkMode = _prefs?.getBool(_themePreferenceKey) ?? false;
      notifyListeners();
    } catch (_) {
      _isDarkMode = false;
      notifyListeners();
    }
  }

  Future<void> _saveThemePreference() async {
    try {
      _prefs ??= await SharedPreferences.getInstance();
      await _prefs?.setBool(_themePreferenceKey, _isDarkMode);
    } catch (_) {
      // Ignore persistence failures and keep runtime state.
    }
  }
}
