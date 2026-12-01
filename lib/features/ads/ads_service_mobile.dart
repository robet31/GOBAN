import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// Owns SDK startup and consent only. Failures must never block core repairs.
class AdsService {
  AdsService._();

  static bool _initialized = false;

  static bool get _isSupportedPlatform =>
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;

  static Future<void> initialize() async {
    if (_initialized || !_isSupportedPlatform) return;
    _initialized = true;

    try {
      await MobileAds.instance.initialize();
    } catch (_) {
      // Ads are optional; retrying on a later launch is sufficient.
      _initialized = false;
      return;
    }

    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () {
        ConsentForm.loadAndShowConsentFormIfRequired((_) {});
      },
      (_) {},
    );
  }

  static Future<bool> canRequestAds() async {
    if (!_isSupportedPlatform) return false;
    try {
      return await ConsentInformation.instance.canRequestAds();
    } catch (_) {
      return false;
    }
  }

  static Future<void> showPrivacyOptions() async {
    if (!_isSupportedPlatform) return;
    try {
      await ConsentForm.showPrivacyOptionsForm((_) {});
    } catch (_) {
      // The entry point remains harmless when UMP is unavailable or offline.
    }
  }
}
