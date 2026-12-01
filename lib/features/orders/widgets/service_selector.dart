import 'package:flutter/material.dart';
import '../../../core/constants/enums.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/selection_tile.dart';

/// Service type selector widget for order creation.
class ServiceSelector extends StatelessWidget {
  final ServiceType? selected;
  final ValueChanged<ServiceType> onChanged;
  final List<String>? supportedServices;

  const ServiceSelector({
    super.key,
    this.selected,
    required this.onChanged,
    this.supportedServices,
  });

  bool _isSupported(ServiceType service) {
    if (supportedServices == null || supportedServices!.isEmpty) {
      return service != ServiceType.other;
    }
    return supportedServices!.contains(service.dbValue);
  }

  @override
  Widget build(BuildContext context) {
    final services = ServiceType.values.where((s) {
      if (s != ServiceType.other) return true;
      return supportedServices?.contains(ServiceType.other.dbValue) ?? false;
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Pilih Layanan',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: AppSpacing.medium),
        ...services.map((service) {
          final supported = _isSupported(service);
          return _ServiceTile(
            service: service,
            isSelected: selected == service,
            enabled: supported,
            onTap: () => onChanged(service),
          );
        }),
      ],
    );
  }
}

class _ServiceTile extends StatelessWidget {
  final ServiceType service;
  final bool isSelected;
  final bool enabled;
  final VoidCallback onTap;

  const _ServiceTile({
    required this.service,
    required this.isSelected,
    required this.enabled,
    required this.onTap,
  });

  IconData get _icon {
    switch (service) {
      case ServiceType.tambalBan:
        return Icons.tire_repair;
      case ServiceType.gantiBan:
        return Icons.autorenew;
      case ServiceType.gantiOli:
        return Icons.opacity;
      case ServiceType.servisMesin:
        return Icons.build;
      case ServiceType.other:
        return Icons.miscellaneous_services;
    }
  }

  @override
  Widget build(BuildContext context) {
    final priceText = service == ServiceType.other
        ? 'Harga ditentukan teknisi'
        : 'Estimasi ${Formatters.rupiah(service.defaultPrice)}';

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.small),
      child: SelectionTile(
        label: service.label,
        supportingText:
            enabled ? priceText : 'Tidak disediakan oleh teknisi ini',
        selected: isSelected,
        enabled: enabled,
        onTap: enabled ? onTap : null,
        leading: Container(
          width: AppSpacing.controlHeight,
          height: AppSpacing.controlHeight,
          decoration: BoxDecoration(
            color: isSelected ? AppColors.greenLight : AppColors.surfaceMuted,
            borderRadius: BorderRadius.circular(AppSpacing.radiusSmall),
          ),
          child: Icon(
            _icon,
            color: isSelected ? AppColors.greenDark : AppColors.ink,
          ),
        ),
      ),
    );
  }
}
