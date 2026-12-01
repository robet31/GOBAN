/// No-op implementation for web and unsupported platforms.
class AdsService {
  AdsService._();

  static Future<void> initialize() async {}

  static Future<bool> canRequestAds() async => false;

  static Future<void> showPrivacyOptions() async {}
}
