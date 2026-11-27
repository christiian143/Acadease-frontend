import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ThemeController {
  static const String _themeKey = 'acadease_theme';

  static final ValueNotifier<ThemeMode> themeMode =
  ValueNotifier<ThemeMode>(ThemeMode.light);

  // ================= LOAD SAVED THEME =================

  static Future<void> loadTheme() async {
    final prefs = await SharedPreferences.getInstance();

    final savedTheme = prefs.getString(_themeKey);

    switch (savedTheme) {
      case 'dark':
        themeMode.value = ThemeMode.dark;
        break;

      case 'system':
        themeMode.value = ThemeMode.system;
        break;

      default:
        themeMode.value = ThemeMode.light;
    }
  }

  // ================= CHANGE THEME =================

  static Future<void> setTheme(ThemeMode mode) async {
    themeMode.value = mode;

    final prefs = await SharedPreferences.getInstance();

    await prefs.setString(
      _themeKey,
      mode.name,
    );
  }
}