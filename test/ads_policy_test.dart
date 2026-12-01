import 'package:flutter_test/flutter_test.dart';
import 'package:goban/core/constants/enums.dart';
import 'package:goban/features/ads/ads_config.dart';
import 'package:goban/features/ads/ads_service.dart';

void main() {
  group('AdsConfig placement policy', () {
    test('allows banner ads only on customer profile and completed history',
        () {
      expect(
        AdsConfig.isPlacementAllowed(
          AdPlacement.customerProfileBanner,
          role: UserRole.customer,
        ),
        isTrue,
      );
      expect(
        AdsConfig.isPlacementAllowed(
          AdPlacement.completedOrderHistoryBanner,
          role: UserRole.customer,
          hasCompletedOrder: true,
        ),
        isTrue,
      );
      expect(
        AdsConfig.isPlacementAllowed(
          AdPlacement.completedOrderHistoryBanner,
          role: UserRole.customer,
          hasCompletedOrder: false,
        ),
        isFalse,
      );
    });

    test('excludes technician, admin, and disruptive ad placements', () {
      expect(
        AdsConfig.isPlacementAllowed(
          AdPlacement.customerProfileBanner,
          role: UserRole.technician,
        ),
        isFalse,
      );
      expect(
        AdsConfig.isPlacementAllowed(
          AdPlacement.customerProfileBanner,
          role: UserRole.admin,
        ),
        isFalse,
      );
      expect(AdsConfig.isPlacementAllowed(AdPlacement.interstitial), isFalse);
      expect(AdsConfig.isPlacementAllowed(AdPlacement.appOpen), isFalse);
      expect(AdsConfig.isPlacementAllowed(AdPlacement.native), isFalse);
    });
  });

  test('all production unit IDs are centrally represented', () {
    expect(AdsConfig.productionUnitIds.banner,
        'ca-app-pub-2552969431971131/5473053990');
    expect(
      AdsConfig.productionUnitIds.interstitial,
      'ca-app-pub-2552969431971131/7920922234',
    );
    expect(AdsConfig.productionUnitIds.native,
        'ca-app-pub-2552969431971131/4192596061');
    expect(
      AdsConfig.productionUnitIds.appOpenPrimary,
      'ca-app-pub-2552969431971131/2696092234',
    );
    expect(
      AdsConfig.productionUnitIds.appOpenReserve,
      'ca-app-pub-2552969431971131/4080097183',
    );
  });

  test('disabled ad integration never requests an ad during startup', () async {
    await AdsService.initialize();

    expect(await AdsService.canRequestAds(), isFalse);
  });
}
