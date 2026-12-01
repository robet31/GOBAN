import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import 'bango_mascot.dart';
import 'outlined_surface.dart';

enum StatePanelTone { neutral, error, success, warning, info }

/// A centered message for empty, error, and completion states.
class StatePanel extends StatelessWidget {
  final String title;
  final String? message;
  final IconData icon;
  final Widget? action;
  final StatePanelTone tone;
  final BanGoPose? mascotPose;

  const StatePanel({
    super.key,
    required this.title,
    this.message,
    required this.icon,
    this.action,
    this.tone = StatePanelTone.neutral,
    this.mascotPose,
  });

  Color get _toneColor {
    switch (tone) {
      case StatePanelTone.neutral:
        return AppColors.inkMuted;
      case StatePanelTone.error:
        return AppColors.error;
      case StatePanelTone.success:
        return AppColors.success;
      case StatePanelTone.warning:
        return AppColors.warning;
      case StatePanelTone.info:
        return AppColors.info;
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Semantics(
      container: true,
      label: title,
      excludeSemantics: true,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.page),
          child: OutlinedSurface(
            color: AppColors.surface,
            padding: const EdgeInsets.all(AppSpacing.page),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (mascotPose != null)
                    BanGoMascot(pose: mascotPose!, width: 120)
                  else
                    Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: _toneColor.withAlpha(24),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(icon, size: 32, color: _toneColor),
                    ),
                  const SizedBox(height: AppSpacing.medium),
                  Text(
                    title,
                    style: textTheme.titleLarge,
                    textAlign: TextAlign.center,
                  ),
                  if (message != null) ...[
                    const SizedBox(height: AppSpacing.xSmall),
                    Text(
                      message!,
                      style: textTheme.bodyMedium?.copyWith(
                        color: AppColors.inkMuted,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                  if (action != null) ...[
                    const SizedBox(height: AppSpacing.large),
                    action!,
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
