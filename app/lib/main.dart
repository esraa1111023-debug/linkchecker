import 'package:linkcheck_core/linkcheck_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'l10n/app_localizations.dart';
import 'screens/history_screen.dart';
import 'screens/home_screen.dart';
import 'screens/settings_screen.dart';
import 'services/storage_service.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final storage = await StorageService.init();
  runApp(UrlUnshortenerApp(storage: storage));
}

class UrlUnshortenerApp extends StatefulWidget {
  const UrlUnshortenerApp({
    super.key,
    required this.storage,
  });

  final StorageService storage;

  @override
  State<UrlUnshortenerApp> createState() => _UrlUnshortenerAppState();
}

class _UrlUnshortenerAppState extends State<UrlUnshortenerApp> {
  late Locale _locale;
  late ThemeMode _themeMode;
  late String _serverUrl;
  late List<ScanResult> _history;
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    _locale = widget.storage.getLocale();
    _themeMode = widget.storage.getThemeMode();
    _serverUrl = widget.storage.getServerUrl();
    _history = widget.storage.getHistory();
  }

  Future<void> _setLocale(Locale locale) async {
    await widget.storage.saveLocale(locale);
    setState(() => _locale = locale);
  }

  Future<void> _toggleLocale() async {
    final next =
        _locale.languageCode == 'ar' ? const Locale('en') : const Locale('ar');
    await _setLocale(next);
  }

  Future<void> _setThemeMode(ThemeMode mode) async {
    await widget.storage.saveThemeMode(mode);
    setState(() => _themeMode = mode);
  }

  Future<void> _toggleThemeMode() async {
    final next =
        _themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    await _setThemeMode(next);
  }

  Future<void> _saveServerUrl(String url) async {
    await widget.storage.saveServerUrl(url);
    setState(() => _serverUrl = url);
  }

  Future<void> _addScanResult(ScanResult result) async {
    final updated = await widget.storage.addScanResult(result);
    setState(() => _history = updated);
  }

  Future<void> _clearHistory() async {
    await widget.storage.clearHistory();
    setState(() => _history = []);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      onGenerateTitle: (ctx) => AppLocalizations.of(ctx).text('appTitle'),
      locale: _locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: _themeMode,
      home: Builder(
        builder: (context) {
          final l10n = AppLocalizations.of(context);
          final pages = [
            HomeScreen(
              recentScans: _history,
              serverUrl: _serverUrl,
              onScanCompleted: _addScanResult,
              onToggleLanguage: _toggleLocale,
              onToggleTheme: _toggleThemeMode,
              onOpenHistoryTab: () => setState(() => _selectedIndex = 1),
            ),
            HistoryScreen(
              history: _history,
              onClearHistory: _clearHistory,
            ),
            SettingsScreen(
              currentLocale: _locale,
              currentThemeMode: _themeMode,
              serverUrl: _serverUrl,
              onChangeLocale: _setLocale,
              onChangeThemeMode: _setThemeMode,
              onSaveServerUrl: _saveServerUrl,
              onClearHistory: _clearHistory,
            ),
          ];

          return Scaffold(
            body: IndexedStack(
              index: _selectedIndex,
              children: pages,
            ),
            bottomNavigationBar: NavigationBar(
              selectedIndex: _selectedIndex,
              onDestinationSelected: (index) {
                setState(() => _selectedIndex = index);
              },
              destinations: [
                NavigationDestination(
                  icon: const Icon(Icons.home_outlined),
                  selectedIcon: const Icon(Icons.home_rounded),
                  label: l10n.text('homeTab'),
                ),
                NavigationDestination(
                  icon: const Icon(Icons.history_outlined),
                  selectedIcon: const Icon(Icons.history_rounded),
                  label: l10n.text('historyTab'),
                ),
                NavigationDestination(
                  icon: const Icon(Icons.settings_outlined),
                  selectedIcon: const Icon(Icons.settings_rounded),
                  label: l10n.text('settingsTab'),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
