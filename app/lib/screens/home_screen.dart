import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_localizations.dart';
import '../models/scan_result.dart';
import '../services/gemini_ai_service.dart';
import '../services/local_analyzer.dart';
import '../services/url_inspector_service.dart';
import '../theme/app_theme.dart';
import '../widgets/scan_history_tile.dart';
import 'result_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.recentScans,
    required this.geminiApiKey,
    required this.onScanCompleted,
    required this.onToggleLanguage,
    required this.onToggleTheme,
    required this.onOpenHistoryTab,
    this.inspectorService,
    this.geminiService,
  });

  final List<ScanResult> recentScans;
  final String geminiApiKey;
  final Future<void> Function(ScanResult result) onScanCompleted;
  final VoidCallback onToggleLanguage;
  final VoidCallback onToggleTheme;
  final VoidCallback onOpenHistoryTab;
  final UrlInspectorService? inspectorService;
  final GeminiAiService? geminiService;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _formKey = GlobalKey<FormState>();
  final _urlController = TextEditingController();

  late final UrlInspectorService _inspector =
      widget.inspectorService ?? UrlInspectorService();
  late final GeminiAiService _gemini =
      widget.geminiService ?? GeminiAiService();

  bool _isScanning = false;

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  String? _validateUrl(String? value, AppLocalizations l10n) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return l10n.text('emptyUrlError');
    }
    final uri = Uri.tryParse(trimmed);
    if (uri == null ||
        !uri.hasScheme ||
        !uri.hasAuthority ||
        (uri.scheme != 'http' && uri.scheme != 'https')) {
      return l10n.text('invalidUrlError');
    }
    return null;
  }

  Future<void> _pasteFromClipboard(AppLocalizations l10n) async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim() ?? '';
    if (!mounted) return;
    if (text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.text('clipboardEmpty'))),
      );
      return;
    }
    setState(() {
      _urlController.text = text;
    });
  }

  Future<void> _startScan(AppLocalizations l10n) async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isScanning = true);

    try {
      final inspection = await _inspector.inspect(_urlController.text.trim());

      // Offline analysis always runs: works with no key and no AI.
      AiAnalysis aiAnalysis = const LocalAnalyzer().analyze(
        languageCode: l10n.locale.languageCode,
        originalUrl: inspection.originalUrl,
        finalUrl: inspection.finalUrl,
        redirects: inspection.redirects,
        metadata: inspection.metadata,
      );
      String? aiError;

      // Gemini, when a key exists, refines it. Never lowers the offline rating.
      if (widget.geminiApiKey.trim().isNotEmpty) {
        try {
          final g = await _gemini.analyzeUrl(
            apiKey: widget.geminiApiKey,
            languageCode: l10n.locale.languageCode,
            originalUrl: inspection.originalUrl,
            finalUrl: inspection.finalUrl,
            redirects: inspection.redirects,
            metadata: inspection.metadata,
          );
          final worst =
              g.recommendedStatus.index >= aiAnalysis.recommendedStatus.index
                  ? g.recommendedStatus
                  : aiAnalysis.recommendedStatus;
          aiAnalysis = AiAnalysis(
            expectedPageType: g.expectedPageType,
            expectedOwner: g.expectedOwner,
            expectedBehavior: g.expectedBehavior,
            securitySummary: g.securitySummary,
            securityBullets: {
              ...aiAnalysis.securityBullets,
              ...g.securityBullets,
            }.toList(),
            recommendedStatus: worst,
          );
        } catch (_) {
          // Keep the offline result.
        }
      }
      final finalStatus = aiAnalysis.recommendedStatus;

      final result = ScanResult(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        originalUrl: inspection.originalUrl,
        finalUrl: inspection.finalUrl,
        scannedAt: DateTime.now(),
        status: finalStatus,
        redirects: inspection.redirects,
        metadata: inspection.metadata,
        aiAnalysis: aiAnalysis,
        aiError: aiError,
      );

      await widget.onScanCompleted(result);
      if (!mounted) return;

      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ResultScreen(result: result),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${l10n.text('scanErrorTitle')}: $e'),
          backgroundColor: AppColors.dangerous,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isScanning = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final topRecent = widget.recentScans.take(5).toList();

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const Icon(Icons.shield_rounded, color: AppColors.secondary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                l10n.text('appTitle'),
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: widget.onToggleLanguage,
            child: Text(
              l10n.isArabic ? 'EN' : 'عربي',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
          IconButton(
            tooltip: isDark ? l10n.text('lightMode') : l10n.text('darkMode'),
            onPressed: widget.onToggleTheme,
            icon: Icon(
              isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: isDark
                          ? [const Color(0xFF1E3A8A), const Color(0xFF0F172A)]
                          : [AppColors.primary, const Color(0xFF1D4ED8)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.text('heroTitle'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        l10n.text('heroSubtitle'),
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.88),
                          fontSize: 13.5,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextFormField(
                          controller: _urlController,
                          keyboardType: TextInputType.url,
                          textInputAction: TextInputAction.done,
                          textDirection: TextDirection.ltr,
                          validator: (v) => _validateUrl(v, l10n),
                          onFieldSubmitted: (_) {
                            if (!_isScanning) _startScan(l10n);
                          },
                          decoration: InputDecoration(
                            labelText: l10n.text('urlFieldLabel'),
                            hintText: l10n.text('urlFieldHint'),
                            prefixIcon: const Icon(Icons.link_rounded),
                            suffixIcon: _urlController.text.isNotEmpty
                                ? IconButton(
                                    onPressed: () {
                                      setState(() => _urlController.clear());
                                    },
                                    icon: const Icon(Icons.clear_rounded),
                                  )
                                : null,
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            OutlinedButton.icon(
                              onPressed: _isScanning
                                  ? null
                                  : () => _pasteFromClipboard(l10n),
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 14,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              icon: const Icon(Icons.content_paste_rounded),
                              label: Text(l10n.text('paste')),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: FilledButton.icon(
                                onPressed:
                                    _isScanning ? null : () => _startScan(l10n),
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppColors.secondary,
                                  foregroundColor: Colors.white,
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 14),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                icon: _isScanning
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Icon(Icons.search_rounded),
                                label: Text(
                                  _isScanning
                                      ? l10n.text('scanning')
                                      : l10n.text('scanLink'),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      l10n.text('recentScans'),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (widget.recentScans.length > 5)
                      TextButton(
                        onPressed: widget.onOpenHistoryTab,
                        child: Text(l10n.text('viewAll')),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                if (topRecent.isEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Text(
                        l10n.text('noRecentScans'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(height: 1.5),
                      ),
                    ),
                  )
                else
                  ...topRecent.map(
                    (item) => ScanHistoryTile(
                      result: item,
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => ResultScreen(result: item),
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
