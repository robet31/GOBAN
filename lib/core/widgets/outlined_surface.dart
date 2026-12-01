import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// A structural surface with the shared Goban outline treatment.
class OutlinedSurface extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final Color? color;
  final BorderRadius? borderRadius;
  final BorderSide? borderSide;

  const OutlinedSurface({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.medium),
    this.margin,
    this.color,
    this.borderRadius,
    this.borderSide,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? AppColors.surface,
        borderRadius:
            borderRadius ?? BorderRadius.circular(AppSpacing.radiusLarge),
        border: Border.fromBorderSide(
          borderSide ?? const BorderSide(color: AppColors.outlineVariant),
        ),
      ),
      child: child,
    );
  }
}
