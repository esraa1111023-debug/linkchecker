import 'package:linkcheck_core/linkcheck_core.dart';
import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../theme/app_theme.dart';

class StatusVisuals {
  const StatusVisuals({
    required this.color,
    required this.icon,
    required this.label,
    required this.subtitle,
  });

  final Color color;
  final IconData icon;
  final String label;
  final String subtitle;

  static StatusVisuals of(SecurityStatus status, AppLocalizations l10n) {
    switch (status) {
      case SecurityStatus.safe:
        return StatusVisuals(
          color: AppColors.safe,
          icon: Icons.verified_user_rounded,
          label: l10n.text('safeLabel'),
          subtitle: l10n.text('safeSubtitle'),
        );
      case SecurityStatus.suspicious:
        return StatusVisuals(
          color: AppColors.suspicious,
          icon: Icons.warning_amber_rounded,
          label: l10n.text('suspiciousLabel'),
          subtitle: l10n.text('suspiciousSubtitle'),
        );
      case SecurityStatus.dangerous:
        return StatusVisuals(
          color: AppColors.dangerous,
          icon: Icons.gpp_bad_rounded,
          label: l10n.text('dangerousLabel'),
          subtitle: l10n.text('dangerousSubtitle'),
        );
    }
  }
}

class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.status,
    this.compact = false,
  });

  final SecurityStatus status;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final visuals = StatusVisuals.of(status, l10n);

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 10 : 12,
        vertical: compact ? 4 : 6,
      ),
      decoration: BoxDecoration(
        color: visuals.color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: visuals.color.withValues(alpha: 0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            visuals.icon,
            size: compact ? 14 : 16,
            color: visuals.color,
          ),
          const SizedBox(width: 5),
          Text(
            visuals.label,
            style: TextStyle(
              color: visuals.color,
              fontSize: compact ? 12 : 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
