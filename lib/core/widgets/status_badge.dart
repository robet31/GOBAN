import 'package:flutter/material.dart';
import '../../core/constants/enums.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// Status badge chip with icon + text + domain color (never color alone).
class StatusBadge extends StatelessWidget {
  final OrderStatus status;
  final double fontSize;

  const StatusBadge({
    super.key,
    required this.status,
    this.fontSize = 12,
  });

  Color get _color {
    switch (status) {
      case OrderStatus.waiting:
        return AppColors.statusWaiting;
      case OrderStatus.accepted:
        return AppColors.statusAccepted;
      case OrderStatus.ongoing:
        return AppColors.statusOngoing;
      case OrderStatus.completed:
        return AppColors.statusCompleted;
      case OrderStatus.cancelled:
        return AppColors.statusCancelled;
    }
  }

  IconData get _icon {
    switch (status) {
      case OrderStatus.waiting:
        return Icons.hourglass_top_rounded;
      case OrderStatus.accepted:
        return Icons.check_circle_outline_rounded;
      case OrderStatus.ongoing:
        return Icons.build_circle_outlined;
      case OrderStatus.completed:
        return Icons.task_alt_rounded;
      case OrderStatus.cancelled:
        return Icons.cancel_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Status: ${status.label}',
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: 10,
          vertical: 6,
        ),
        decoration: BoxDecoration(
          color: _color.withAlpha(28),
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: _color.withAlpha(110)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(_icon, size: fontSize + 2, color: _color),
            const SizedBox(width: AppSpacing.xSmall),
            Flexible(
              child: Text(
                status.label,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: fontSize,
                  fontWeight: FontWeight.w700,
                  color: _color,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Generic status pill for non-order domain states (online, pending, verified).
class StatusPill extends StatelessWidget {
  final String label;
  final Color color;
  final IconData icon;

  const StatusPill({
    super.key,
    required this.label,
    required this.color,
    this.icon = Icons.circle,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: color.withAlpha(26),
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: color.withAlpha(90)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: color),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
