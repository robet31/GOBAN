import 'package:flutter/material.dart';
import '../../../core/constants/enums.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/outlined_surface.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../models/order_model.dart';

/// Order card widget for lists.
class OrderCard extends StatelessWidget {
  final OrderModel order;
  final VoidCallback? onTap;
  final bool showActions;
  final VoidCallback? onAccept;
  final VoidCallback? onReject;

  const OrderCard({
    super.key,
    required this.order,
    this.onTap,
    this.showActions = false,
    this.onAccept,
    this.onReject,
  });

  @override
  Widget build(BuildContext context) {
    return OutlinedSurface(
      margin: const EdgeInsets.symmetric(
        horizontal: AppSpacing.medium,
        vertical: 6,
      ),
      padding: EdgeInsets.zero,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppSpacing.radiusLarge),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.medium),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: AppColors.greenLight,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.two_wheeler_outlined,
                        color: AppColors.greenDark,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            order.serviceLabel,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          Text(
                            Formatters.relativeTime(order.createdAt),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.small),
                    Flexible(child: StatusBadge(status: order.status)),
                  ],
                ),
                const SizedBox(height: 12),
                if (order.customerName != null)
                  _infoRow(context, Icons.person_outline, order.customerName!),
                if (order.technicianName != null)
                  _infoRow(
                      context, Icons.build_outlined, order.technicianName!),
                if (order.customerAddress != null)
                  _infoRow(
                    context,
                    Icons.location_on_outlined,
                    order.customerAddress!,
                    maxLines: 1,
                  ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      order.price != null && order.price! > 0
                          ? Formatters.rupiah(order.price!)
                          : 'Harga ditentukan teknisi',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            color: AppColors.green,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    if (order.distanceKm != null)
                      Text(
                        Formatters.distanceKm(order.distanceKm!),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                  ],
                ),
                if (showActions && order.status == OrderStatus.waiting) ...[
                  const SizedBox(height: AppSpacing.medium),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: onReject,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.error,
                            side: const BorderSide(color: AppColors.error),
                          ),
                          child: const Text('Tolak'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: onAccept,
                          child: const Text('Terima'),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _infoRow(
    BuildContext context,
    IconData icon,
    String text, {
    int maxLines = 2,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Icon(icon, size: 15, color: AppColors.inkMuted),
          const SizedBox(width: AppSpacing.small),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.bodySmall,
              maxLines: maxLines,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
