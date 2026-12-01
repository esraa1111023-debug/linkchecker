import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../theme/app_theme.dart';
import '../widgets/info_card.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.currentLocale,
    required this.currentThemeMode,
    required this.serverUrl,
    required this.onChangeLocale,
    required this.onChangeThemeMode,
    required this.onSaveServerUrl,
    required this.onClearHistory,
  });

  final Locale currentLocale;
  final ThemeMode currentThemeMode;
  final String serverUrl;
  final Future<void> Function(Locale locale) onChangeLocale;
  final Future<void> Function(ThemeMode mode) onChangeThemeMode;
  final Future<void> Function(String url) onSaveServerUrl;
  final Future<void> Function() onClearHistory;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController _serverController;

  @override
  void initState() {
    super.initState();
    _serverController = TextEditingController(text: widget.serverUrl);
  }

  @override
  void didUpdateWidget(covariant SettingsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.serverUrl != widget.serverUrl &&
        _serverController.text != widget.serverUrl) {
      _serverController.text = widget.serverUrl;
    }
  }

  @override
  void dispose() {
    _serverController.dispose();
    super.dispose();
  }

  Future<void> _saveServer(AppLocalizations l10n) async {
    await widget.onSaveServerUrl(_serverController.text.trim());
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.text('serverSaved'))),
    );
  }

  Future<void> _confirmClearHistory(AppLocalizations l10n) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.text('clearHistoryConfirmTitle')),
        content: Text(l10n.text('clearHistoryConfirmBody')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.text('cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.text('confirm')),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await widget.onClearHistory();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.text('historyCleared'))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          l10n.text('settingsTitle'),
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            InfoCard(
              title: l10n.text('serverTitle'),
              icon: Icons.dns_rounded,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _serverController,
                    textDirection: TextDirection.ltr,
                    keyboardType: TextInputType.url,
                    decoration: InputDecoration(
                      hintText: l10n.text('serverHint'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n.text('serverHelper'),
                    style: const TextStyle(fontSize: 12.5, height: 1.45),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: () => _saveServer(l10n),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.secondary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    icon: const Icon(Icons.save_rounded),
                    label: Text(l10n.text('saveServer')),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            InfoCard(
              title: l10n.text('languageTitle'),
              icon: Icons.language_rounded,
              child: SegmentedButton<String>(
                segments: [
                  ButtonSegment<String>(
                    value: 'ar',
                    label: Text(l10n.text('arabic')),
                  ),
                  ButtonSegment<String>(
                    value: 'en',
                    label: Text(l10n.text('english')),
                  ),
                ],
                selected: {widget.currentLocale.languageCode},
                onSelectionChanged: (selection) {
                  widget.onChangeLocale(Locale(selection.first));
                },
              ),
            ),
            const SizedBox(height: 14),
            InfoCard(
              title: l10n.text('themeTitle'),
              icon: Icons.palette_outlined,
              child: SegmentedButton<ThemeMode>(
                segments: [
                  ButtonSegment<ThemeMode>(
                    value: ThemeMode.light,
                    icon: const Icon(Icons.light_mode_rounded),
                    label: Text(l10n.text('lightMode')),
                  ),
                  ButtonSegment<ThemeMode>(
                    value: ThemeMode.dark,
                    icon: const Icon(Icons.dark_mode_rounded),
                    label: Text(l10n.text('darkMode')),
                  ),
                ],
                selected: {widget.currentThemeMode},
                onSelectionChanged: (selection) {
                  widget.onChangeThemeMode(selection.first);
                },
              ),
            ),
            const SizedBox(height: 14),
            InfoCard(
              title: l10n.text('dataManagementTitle'),
              icon: Icons.storage_rounded,
              accentColor: AppColors.dangerous,
              child: OutlinedButton.icon(
                onPressed: () => _confirmClearHistory(l10n),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.dangerous,
                  side: const BorderSide(color: AppColors.dangerous),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                icon: const Icon(Icons.delete_forever_rounded),
                label: Text(l10n.text('clearHistory')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
