import 'package:flutter/widgets.dart';

import '../../../core/constants/enums.dart';
import '../ads_config.dart';

/// Keeps web and unsupported targets free of Mobile Ads platform views.
class AdaptiveBanner extends StatelessWidget {
  const AdaptiveBanner({
    super.key,
    required this.placement,
    required this.role,
    this.hasCompletedOrder = false,
  });

  final AdPlacement placement;
  final UserRole role;
  final bool hasCompletedOrder;

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
