import 'package:flutter/material.dart';

import '../../../core/constants/enums.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/status_badge.dart';
import '../bloc/map_event.dart';
import 'pulsing_dot.dart';

/// Compact, elevated pill control used over the map canvas.
class MapOverlayControl extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onPressed;
  final Color? backgroundColor;
  final Color? foregroundColor;

  const MapOverlayControl({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.backgroundColor,
    this.foregroundColor,
  });

  @override
  Widget build(BuildContext context) {
    final bg = backgroundColor ?? AppColors.surface;
    final fg = foregroundColor ?? AppColors.ink;
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: bg,
        elevation: 2,
        shadowColor: const Color(0x1F000000),
        shape: StadiumBorder(
          side: BorderSide(
            color: backgroundColor != null
                ? backgroundColor!
                : AppColors.outlineVariant,
          ),
        ),
        child: InkWell(
          onTap: onPressed,
          customBorder: const StadiumBorder(),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 19, color: fg),
                  const SizedBox(width: 6),
                  Text(
                    label,
                    style: Theme.of(context)
                        .textTheme
                        .labelLarge
                        ?.copyWith(color: fg),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Outlined map status message that keeps recovery actions visible.
class MapStatusNotice extends StatelessWidget {
  final IconData icon;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  const MapStatusNotice({
    super.key,
    required this.icon,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        liveRegion: true,
        label: message,
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
          decoration: BoxDecoration(
            color: AppColors.surface.withAlpha(245),
            borderRadius: BorderRadius.circular(AppSpacing.radiusMedium),
            border: Border.all(color: AppColors.outlineVariant),
            boxShadow: AppColors.cardShadow,
          ),
          child: Row(
            children: [
              Icon(icon, size: 18, color: AppColors.green),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  message,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.ink,
                      ),
                ),
              ),
              if (actionLabel != null && onAction != null)
                TextButton(
                  onPressed: onAction,
                  style: TextButton.styleFrom(
                    minimumSize: const Size(48, 40),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                  ),
                  child: Text(actionLabel!),
                ),
            ],
          ),
        ),
      );
}

/// Distinguishes verified online technicians from user-contributed locations.
class MapProviderMarker extends StatelessWidget {
  final MarkerData marker;

  const MapProviderMarker({super.key, required this.marker});

  @override
  Widget build(BuildContext context) {
    if (marker.type == MarkerType.technician) {
      return Semantics(
        label:
            '${marker.name}, teknisi ${marker.isOnline == true ? 'online' : 'tersedia'}',
        button: true,
        child: PulsingDot(
          size: 38,
          color: AppColors.green,
          animate: marker.isOnline == true,
        ),
      );
    }

    return Semantics(
      label: '${marker.name}, lokasi kontribusi komunitas',
      button: true,
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: AppColors.accentOrange,
          border: Border.all(color: AppColors.surface, width: 2.5),
          borderRadius: BorderRadius.circular(10),
          boxShadow: AppColors.cardShadow,
        ),
        child: const Icon(
          Icons.place_rounded,
          color: AppColors.surface,
          size: 20,
        ),
      ),
    );
  }
}

/// Detail panel / bottom sheet for a selected map provider.
class ProviderDetailPanel extends StatelessWidget {
  final MarkerData marker;
  final VoidCallback onClose;
  final VoidCallback? onOrder;
  final EdgeInsetsGeometry margin;

  const ProviderDetailPanel({
    super.key,
    required this.marker,
    required this.onClose,
    this.onOrder,
    this.margin = const EdgeInsets.all(AppSpacing.medium),
  });

  @override
  Widget build(BuildContext context) {
    final isTechnician = marker.type == MarkerType.technician;
    final location = marker.locationModel;

    return Semantics(
      container: true,
      label: 'Detail ${marker.name}',
      child: Container(
        margin: margin,
        padding: const EdgeInsets.all(AppSpacing.medium),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.outlineVariant),
          boxShadow: AppColors.elevatedShadow,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: AppColors.outlineVariant,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _ProviderSymbol(type: marker.type),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        marker.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (isTechnician)
                            StatusPill(
                              label: marker.isOnline == true
                                  ? 'Online'
                                  : 'Terverifikasi',
                              color: AppColors.green,
                              icon: Icons.verified_rounded,
                            )
                          else
                            StatusPill(
                              label: location?.category.label ?? 'Komunitas',
                              color: AppColors.accentOrange,
                              icon: Icons.place_outlined,
                            ),
                          if (marker.rating != null)
                            Text(
                              'Rating ${Formatters.rating(marker.rating!, marker.reviewCount ?? 0)}',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Tutup detail penyedia',
                  onPressed: onClose,
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 14,
              runSpacing: 8,
              children: [
                if (marker.distanceKm != null)
                  _MetaItem(
                    Icons.near_me_outlined,
                    Formatters.distanceKm(marker.distanceKm!),
                  ),
                if (marker.priceEstimate != null && marker.priceEstimate! > 0)
                  _MetaItem(
                    Icons.payments_outlined,
                    'Mulai ${Formatters.rupiah(marker.priceEstimate!)}',
                    color: AppColors.greenDark,
                  ),
                if (location?.address != null && location!.address!.isNotEmpty)
                  _MetaItem(Icons.location_on_outlined, location.address!),
                if (location?.phone != null && location!.phone!.isNotEmpty)
                  _MetaItem(
                    Icons.phone_outlined,
                    Formatters.phoneNumber(location.phone!),
                  ),
              ],
            ),
            if (marker.services?.isNotEmpty ?? false) ...[
              const SizedBox(height: 12),
              Text(
                marker.services!.map(_formatServiceName).join('  |  '),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppColors.ink,
                    ),
              ),
            ],
            if (!isTechnician) ...[
              const SizedBox(height: 10),
              Text(
                'Titik lokasi hasil kontribusi komunitas yang telah disetujui.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            if (onOrder != null) ...[
              const SizedBox(height: AppSpacing.medium),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: onOrder,
                  icon: const Icon(Icons.arrow_forward),
                  label: const Text('Pesan teknisi ini'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  static String _formatServiceName(String raw) {
    final normalized = raw.trim().toLowerCase();
    for (final s in ServiceType.values) {
      if (s.dbValue == normalized) {
        return s == ServiceType.other ? raw : s.label;
      }
      if (s.label.toLowerCase() == normalized) {
        return raw;
      }
    }
    return raw;
  }
}

class _ProviderSymbol extends StatelessWidget {
  final MarkerType type;
  const _ProviderSymbol({required this.type});

  @override
  Widget build(BuildContext context) {
    final isTech = type == MarkerType.technician;
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: isTech ? AppColors.greenLight : AppColors.accentOrangeLight,
        shape: isTech ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: isTech ? null : BorderRadius.circular(12),
        border: Border.all(
          color: isTech ? AppColors.green : AppColors.accentOrange,
          width: 1.5,
        ),
      ),
      child: Icon(
        isTech ? Icons.build_outlined : Icons.place_outlined,
        color: isTech ? AppColors.greenDark : AppColors.accentOrange,
      ),
    );
  }
}

class _MetaItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color? color;
  const _MetaItem(this.icon, this.label, {this.color});

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: color ?? AppColors.inkMuted),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: color ?? AppColors.inkMuted),
            ),
          ),
        ],
      );
}
