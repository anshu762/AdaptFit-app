import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Appearance and accessibility preferences, stored on the device only.
class SettingsController extends ChangeNotifier {
  ThemeMode themeMode = ThemeMode.system;
  bool highContrast = false;
  bool reduceMotion = false;
  bool loaded = false;

  Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      themeMode = ThemeMode.values[(p.getInt('themeMode') ?? 0).clamp(0, 2)];
      highContrast = p.getBool('highContrast') ?? false;
      reduceMotion = p.getBool('reduceMotion') ?? false;
    } catch (_) {
      // Preferences are a nicety; fall back to defaults.
    }
    loaded = true;
    notifyListeners();
  }

  Future<void> _save() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setInt('themeMode', themeMode.index);
      await p.setBool('highContrast', highContrast);
      await p.setBool('reduceMotion', reduceMotion);
    } catch (_) {}
  }

  void setThemeMode(ThemeMode m) {
    themeMode = m;
    notifyListeners();
    _save();
  }

  void setHighContrast(bool v) {
    highContrast = v;
    notifyListeners();
    _save();
  }

  void setReduceMotion(bool v) {
    reduceMotion = v;
    notifyListeners();
    _save();
  }
}
