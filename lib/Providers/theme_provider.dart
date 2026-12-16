import 'package:flutter/material.dart';

/// Holds the app-wide [ThemeMode]. The initial value is set in main.dart;
/// later a Settings screen can call [setThemeMode] to switch at runtime.
class ThemeProvider extends ChangeNotifier {
  ThemeProvider(this._themeMode);

  ThemeMode _themeMode;

  ThemeMode get themeMode => _themeMode;

  void setThemeMode(ThemeMode mode) {
    if (mode == _themeMode) return;
    _themeMode = mode;
    notifyListeners();
  }
}
