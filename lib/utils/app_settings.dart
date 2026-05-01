import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class AppSettings extends ChangeNotifier {
  AppSettings._();

  static final AppSettings instance = AppSettings._();
  static const FlutterSecureStorage _storage = FlutterSecureStorage();

  ThemeMode _themeMode = ThemeMode.light;
  bool _notificationsEnabled = true;

  ThemeMode get themeMode => _themeMode;
  bool get isDarkMode => _themeMode == ThemeMode.dark;
  bool get notificationsEnabled => _notificationsEnabled;

  Future<void> load() async {
    final darkMode = await _storage.read(key: 'dark_mode');
    final notification = await _storage.read(key: 'notification');

    _themeMode = darkMode == 'true' ? ThemeMode.dark : ThemeMode.light;
    _notificationsEnabled = notification != 'false';
    notifyListeners();
  }

  Future<void> setDarkMode(bool value) async {
    _themeMode = value ? ThemeMode.dark : ThemeMode.light;
    await _storage.write(key: 'dark_mode', value: value.toString());
    notifyListeners();
  }

  Future<void> setNotificationsEnabled(bool value) async {
    _notificationsEnabled = value;
    await _storage.write(key: 'notification', value: value.toString());
    notifyListeners();
  }
}
