import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import 'outlined_surface.dart';

/// Compact summary metric for operational views.
class MetricTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData? icon;
  final String? supportingText;
  final Color? accentColor;

  const MetricTile({
    super.key,
    required this.label,
    required this.value,
    this.icon,
    this.supportingText,
    this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final tint = accentColor ?? AppColors.green;

    return Semantics(
      container: true,
      label: '$label: $value',
      excludeSemantics: true,
      child: OutlinedSurface(
        padding: const EdgeInsets.all(AppSpacing.medium),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                if (icon != null) ...[
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: tint.withAlpha(24),
                      borderRadius:
                          BorderRadius.circular(AppSpacing.radiusSmall),
                    ),
                    child: Icon(icon, color: tint, size: 18),
                  ),
                  const SizedBox(width: AppSpacing.small),
                ],
                Expanded(
                  child: Text(
                    label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.labelMedium?.copyWith(
                      color: AppColors.inkMuted,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.small),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                style: textTheme.headlineSmall?.copyWith(
                  color: tint,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (supportingText != null) ...[
              const SizedBox(height: AppSpacing.xSmall),
              Text(
                supportingText!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
