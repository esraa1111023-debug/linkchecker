import 'package:linkcheck_core/linkcheck_core.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class StorageService {
  StorageService(this._prefs);

  final SharedPreferences _prefs;

  static const _languageKey = 'app_language_code';
  static const _themeKey = 'app_theme_mode';
  static const _serverUrlKey = 'server_url';
  static const _historyKey = 'scan_history_v1';
  static const int maxHistoryItems = 100;

  static Future<StorageService> init() async {
    final prefs = await SharedPreferences.getInstance();
    return StorageService(prefs);
  }

  Locale getLocale() {
    final code = _prefs.getString(_languageKey);
    if (code == 'en') return const Locale('en');
    return const Locale('ar');
  }

  Future<void> saveLocale(Locale locale) async {
    await _prefs.setString(_languageKey, locale.languageCode);
  }

  ThemeMode getThemeMode() {
    final value = _prefs.getString(_themeKey);
    if (value == 'dark') return ThemeMode.dark;
    return ThemeMode.light;
  }

  Future<void> saveThemeMode(ThemeMode mode) async {
    await _prefs.setString(
        _themeKey, mode == ThemeMode.dark ? 'dark' : 'light');
  }

  /// Test server address, e.g. http://192.168.1.10:8080. Empty = check on
  /// the phone itself.
  String getServerUrl() {
    return _prefs.getString(_serverUrlKey)?.trim() ?? '';
  }

  Future<void> saveServerUrl(String url) async {
    await _prefs.setString(_serverUrlKey, url.trim());
  }

  List<ScanResult> getHistory() {
    final raw = _prefs.getString(_historyKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      return ScanResult.decodeList(raw);
    } catch (_) {
      return [];
    }
  }

  Future<List<ScanResult>> addScanResult(ScanResult result) async {
    final current = getHistory();
    final updated = [result, ...current];
    if (updated.length > maxHistoryItems) {
      updated.removeRange(maxHistoryItems, updated.length);
    }
    await _prefs.setString(_historyKey, ScanResult.encodeList(updated));
    return updated;
  }

  Future<void> clearHistory() async {
    await _prefs.remove(_historyKey);
  }
}
