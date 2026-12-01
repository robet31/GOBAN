import 'package:flutter/foundation.dart';

import '../../core/constants/enums.dart';

/// The only product surfaces where an ad may be requested.
enum AdPlacement {
  customerProfileBanner,
  completedOrderHistoryBanner,
  interstitial,
  appOpen,
  native,
}

class AdUnitIds {
  const AdUnitIds({
    required this.banner,
    required this.interstitial,
    required this.native,
    required this.appOpenPrimary,
    required this.appOpenReserve,
  });

  final String banner;
  final String interstitial;
  final String native;
  final String appOpenPrimary;
  final String appOpenReserve;
}

/// Central AdMob configuration and the hard placement boundary for Goban.
class AdsConfig {
  AdsConfig._();

  static const String androidAppId = 'ca-app-pub-2552969431971131~1152295914';

  /// Production IDs are public identifiers, not credentials. Keep all formats
  /// here even while their placement is disabled so activation remains audited.
  static const AdUnitIds productionUnitIds = AdUnitIds(
    banner: 'ca-app-pub-2552969431971131/5473053990',
    interstitial: 'ca-app-pub-2552969431971131/7920922234',
    native: 'ca-app-pub-2552969431971131/4192596061',
    appOpenPrimary: 'ca-app-pub-2552969431971131/2696092234',
    appOpenReserve: 'ca-app-pub-2552969431971131/4080097183',
  );

  /// Official Google test IDs. Production ad requests are release-only.
  static const AdUnitIds _androidTestUnitIds = AdUnitIds(
    banner: 'ca-app-pub-3940256099942544/6300978111',
    interstitial: 'ca-app-pub-3940256099942544/1033173712',
    native: 'ca-app-pub-3940256099942544/2247696110',
    appOpenPrimary: 'ca-app-pub-3940256099942544/9257395921',
    appOpenReserve: 'ca-app-pub-3940256099942544/9257395921',
  );

  static const AdUnitIds _iosTestUnitIds = AdUnitIds(
    banner: 'ca-app-pub-3940256099942544/2934735716',
    interstitial: 'ca-app-pub-3940256099942544/4411468910',
    native: 'ca-app-pub-3940256099942544/3986624511',
    appOpenPrimary: 'ca-app-pub-3940256099942544/5575463023',
    appOpenReserve: 'ca-app-pub-3940256099942544/5575463023',
  );

  static AdUnitIds get activeUnitIds {
    if (kReleaseMode) return productionUnitIds;
    return defaultTargetPlatform == TargetPlatform.iOS
        ? _iosTestUnitIds
        : _androidTestUnitIds;
  }

  /// Prohibits ads in maps, orders, tracking, chat, payment, technician, and
  /// admin flows. Only customer profile and completed customer history qualify.
  static bool isPlacementAllowed(
    AdPlacement placement, {
    UserRole? role,
    bool hasCompletedOrder = false,
  }) {
    switch (placement) {
      case AdPlacement.customerProfileBanner:
        return role == UserRole.customer;
      case AdPlacement.completedOrderHistoryBanner:
        return role == UserRole.customer && hasCompletedOrder;
      case AdPlacement.interstitial:
      // Disabled: full-screen interruptions are unsafe around roadside help.
      case AdPlacement.appOpen:
      // Disabled: never block launch or a return to an active repair flow.
      case AdPlacement.native:
        // Disabled: no native platform factory is registered in this app.
        return false;
    }
  }

  static String bannerUnitId() => activeUnitIds.banner;
}
