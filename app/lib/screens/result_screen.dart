import 'package:linkcheck_core/linkcheck_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/app_localizations.dart';
import '../theme/app_theme.dart';
import '../widgets/info_card.dart';
import '../widgets/status_badge.dart';

class ResultScreen extends StatelessWidget {
  const ResultScreen({
    super.key,
    required this.result,
  });

  final ScanResult result;

  Future<void> _copyUrl(BuildContext context, AppLocalizations l10n) async {
    await Clipboard.setData(ClipboardData(text: result.finalUrl));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.text('copiedMessage'))),
    );
  }

  Future<void> _openInBrowser(
      BuildContext context, AppLocalizations l10n) async {
    final uri = Uri.tryParse(result.finalUrl);
    if (uri == null) return;
    final launched = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );
    if (!launched && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.text('openBrowserError'))),
      );
    }
  }

  Future<void> _shareReport(AppLocalizations l10n) async {
    final visuals = StatusVisuals.of(result.status, l10n);
    final buffer = StringBuffer()
      ..writeln(l10n.text('reportHeader'))
      ..writeln('------------------------')
      ..writeln('${l10n.text('statusLabel')}: ${visuals.label}')
      ..writeln('${l10n.text('originalUrlLabel')}: ${result.originalUrl}')
      ..writeln('${l10n.text('finalUrlTitle')}: ${result.finalUrl}')
      ..writeln('${l10n.text('domainLabel')}: ${result.metadata.domain}');

    if (result.analysis != null) {
      final info = result.analysis!;
      buffer
        ..writeln('')
        ..writeln('${l10n.text('expectedPageType')}: ${info.expectedPageType}')
        ..writeln('${l10n.text('expectedOwner')}: ${info.expectedOwner}')
        ..writeln('${l10n.text('expectedBehavior')}: ${info.expectedBehavior}')
        ..writeln('${l10n.text('securityTitle')}: ${info.securitySummary}');
    }

    await Share.share(buffer.toString());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final visuals = StatusVisuals.of(result.status, l10n);
    final info = result.analysis;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          l10n.text('resultTitle'),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: l10n.text('shareReport'),
            onPressed: () => _shareReport(l10n),
            icon: const Icon(Icons.share_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _buildStatusHeaderCard(context, visuals),
            const SizedBox(height: 14),
            _buildExpectedPageCard(context, l10n, info),
            const SizedBox(height: 14),
            _buildFinalUrlCard(context, l10n),
            const SizedBox(height: 14),
            _buildSecurityCard(context, l10n, info, visuals.color),
            const SizedBox(height: 14),
            _buildRedirectChainCard(context, l10n),
            const SizedBox(height: 14),
            _buildMetadataCard(context, l10n),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusHeaderCard(BuildContext context, StatusVisuals visuals) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: visuals.color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: visuals.color.withValues(alpha: 0.45),
          width: 1.5,
        ),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 28,
            backgroundColor: visuals.color,
            foregroundColor: Colors.white,
            child: Icon(visuals.icon, size: 30),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  visuals.label,
                  style: TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    color: visuals.color,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  visuals.subtitle,
                  style: const TextStyle(fontSize: 13.5, height: 1.45),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExpectedPageCard(
    BuildContext context,
    AppLocalizations l10n,
    LinkAnalysis? info,
  ) {
    return InfoCard(
      title: l10n.text('expectedPageTitle'),
      icon: Icons.auto_awesome_rounded,
      accentColor: AppColors.secondary,
      child: info == null
          ? Text(
              l10n.text('noAnalysisNote'),
              style: const TextStyle(height: 1.5),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _KeyValueBlock(
                  label: l10n.text('expectedPageType'),
                  value: info.expectedPageType,
                  highlight: true,
                ),
                const SizedBox(height: 10),
                _KeyValueBlock(
                  label: l10n.text('expectedOwner'),
                  value: info.expectedOwner,
                ),
                const SizedBox(height: 10),
                _KeyValueBlock(
                  label: l10n.text('expectedBehavior'),
                  value: info.expectedBehavior,
                ),
              ],
            ),
    );
  }

  Widget _buildFinalUrlCard(BuildContext context, AppLocalizations l10n) {
    final theme = Theme.of(context);
    return InfoCard(
      title: l10n.text('finalUrlTitle'),
      icon: Icons.link_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.scaffoldBackgroundColor,
              borderRadius: BorderRadius.circular(12),
            ),
            child: SelectableText(
              result.finalUrl,
              textDirection: TextDirection.ltr,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () => _copyUrl(context, l10n),
                icon: const Icon(Icons.copy_rounded, size: 18),
                label: Text(l10n.text('copyLink')),
              ),
              FilledButton.icon(
                onPressed: () => _openInBrowser(context, l10n),
                icon: const Icon(Icons.open_in_new_rounded, size: 18),
                label: Text(l10n.text('openBrowser')),
              ),
              OutlinedButton.icon(
                onPressed: () => _shareReport(l10n),
                icon: const Icon(Icons.share_outlined, size: 18),
                label: Text(l10n.text('shareReport')),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSecurityCard(
    BuildContext context,
    AppLocalizations l10n,
    LinkAnalysis? info,
    Color statusColor,
  ) {
    return InfoCard(
      title: l10n.text('securityTitle'),
      icon: Icons.security_rounded,
      accentColor: statusColor,
      child: info == null
          ? Text(
              l10n.text('noAnalysisNote'),
              style: const TextStyle(height: 1.5),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  info.securitySummary,
                  style: const TextStyle(fontSize: 14, height: 1.55),
                ),
                if (info.securityBullets.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  ...info.securityBullets.map(
                    (bullet) => Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.circle,
                            size: 8,
                            color: statusColor,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              bullet,
                              style: const TextStyle(height: 1.45),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
    );
  }

  Widget _buildRedirectChainCard(BuildContext context, AppLocalizations l10n) {
    final hops = result.redirects;
    return InfoCard(
      title: l10n.text('redirectChainTitle'),
      icon: Icons.alt_route_rounded,
      trailing: Chip(
        label: Text('${l10n.text('hopsCount')}: ${hops.length}'),
        visualDensity: VisualDensity.compact,
      ),
      child: Column(
        children: List.generate(hops.length, (index) {
          final hop = hops[index];
          return Padding(
            padding: EdgeInsets.only(bottom: index == hops.length - 1 ? 0 : 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 13,
                  backgroundColor: Theme.of(context)
                      .colorScheme
                      .secondary
                      .withValues(alpha: 0.16),
                  child: Text(
                    '${index + 1}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Theme.of(context).colorScheme.secondary,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        hop.failure == null
                            ? 'HTTP ${hop.statusCode} • ${hop.domain}'
                            : '${l10n.text(hop.failure == RedirectHop.failurePrivate ? 'hopPrivate' : 'hopUnreachable')} • ${hop.domain}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        hop.url,
                        textDirection: TextDirection.ltr,
                        style: const TextStyle(fontSize: 12.5),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }),
      ),
    );
  }

  Widget _buildMetadataCard(BuildContext context, AppLocalizations l10n) {
    final meta = result.metadata;
    final na = l10n.text('notAvailable');

    return InfoCard(
      title: l10n.text('metadataTitle'),
      icon: Icons.article_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _KeyValueBlock(
            label: l10n.text('pageTitleLabel'),
            value: meta.title?.isNotEmpty == true ? meta.title! : na,
          ),
          const SizedBox(height: 10),
          _KeyValueBlock(
            label: l10n.text('pageDescLabel'),
            value:
                meta.description?.isNotEmpty == true ? meta.description! : na,
          ),
          const SizedBox(height: 10),
          _KeyValueBlock(
            label: l10n.text('domainLabel'),
            value: meta.domain.isNotEmpty ? meta.domain : na,
            isLtr: true,
          ),
          const SizedBox(height: 10),
          _KeyValueBlock(
            label: l10n.text('sslLabel'),
            value: meta.isHttps
                ? l10n.text('sslSecure')
                : l10n.text('sslInsecure'),
          ),
          const SizedBox(height: 10),
          _KeyValueBlock(
            label: l10n.text('contentTypeLabel'),
            value:
                meta.contentType?.isNotEmpty == true ? meta.contentType! : na,
            isLtr: true,
          ),
        ],
      ),
    );
  }
}

class _KeyValueBlock extends StatelessWidget {
  const _KeyValueBlock({
    required this.label,
    required this.value,
    this.highlight = false,
    this.isLtr = false,
  });

  final String label;
  final String value;
  final bool highlight;
  final bool isLtr;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: theme.textTheme.bodySmall?.color?.withValues(alpha: 0.75),
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          textDirection: isLtr ? TextDirection.ltr : null,
          style: TextStyle(
            fontSize: highlight ? 15.5 : 14,
            fontWeight: highlight ? FontWeight.w800 : FontWeight.w500,
            color: highlight ? theme.colorScheme.secondary : null,
            height: 1.45,
          ),
        ),
      ],
    );
  }
}
