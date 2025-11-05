import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Handles app theme (light/dark) with persistence
class ThemeViewModel extends ChangeNotifier {
  static const _prefKey = 'themeMode'; // values: 'light' | 'dark' | 'system'
  static const _cloudBackupKey = 'cloud_backup_enabled';
  static const _cloudProtectedKey = 'cloud_protected_key_enabled';

  ThemeMode _themeMode = ThemeMode.light;
  bool _loaded = false;
  bool _cloudBackupEnabled = true; // default ON
  bool _cloudProtectedKeyEnabled = true; // default ON

  ThemeMode get themeMode => _themeMode;
  bool get isLoaded => _loaded;
  bool get isDark => _themeMode == ThemeMode.dark;
  bool get cloudBackupEnabled => _cloudBackupEnabled;
  bool get cloudProtectedKeyEnabled => _cloudProtectedKeyEnabled;

  ThemeViewModel() {
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final value = prefs.getString(_prefKey);
  _cloudBackupEnabled = prefs.getBool(_cloudBackupKey) ?? true; // default to true when unset
    _cloudProtectedKeyEnabled = prefs.getBool(_cloudProtectedKey) ?? true; // default ON
      switch (value) {
        case 'dark':
          _themeMode = ThemeMode.dark;
          break;
        case 'system':
          _themeMode = ThemeMode.system;
          break;
        case 'light':
        default:
          _themeMode = ThemeMode.light;
      }
    } catch (_) {
      _themeMode = ThemeMode.light;
    } finally {
      _loaded = true;
      notifyListeners();
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefKey, _encode(mode));
    } catch (_) {
      // ignore persistence failure
    }
  }

  Future<void> setDark(bool dark) => setThemeMode(dark ? ThemeMode.dark : ThemeMode.light);
  Future<void> toggle() => setDark(!isDark);

  Future<void> setCloudBackupEnabled(bool enabled) async {
    _cloudBackupEnabled = enabled;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_cloudBackupKey, enabled);
    } catch (_) {
      // ignore persistence failure
    }
  }

  Future<void> setCloudProtectedKeyEnabled(bool enabled) async {
    _cloudProtectedKeyEnabled = enabled;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_cloudProtectedKey, enabled);
    } catch (_) {
      // ignore persistence failure
    }
  }

  String _encode(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.dark:
        return 'dark';
      case ThemeMode.system:
        return 'system';
      case ThemeMode.light:
        return 'light';
    }
  }
}
