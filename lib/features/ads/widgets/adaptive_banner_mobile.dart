import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../../../core/constants/enums.dart';
import '../ads_config.dart';
import '../ads_service.dart';

/// An inline adaptive banner. It reserves space only after an ad has loaded.
class AdaptiveBanner extends StatefulWidget {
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
  State<AdaptiveBanner> createState() => _AdaptiveBannerState();
}

class _AdaptiveBannerState extends State<AdaptiveBanner> {
  BannerAd? _bannerAd;
  bool _loaded = false;

  bool get _isSupportedPlatform =>
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_bannerAd == null && _isSupportedPlatform) {
      _loadBanner();
    }
  }

  Future<void> _loadBanner() async {
    if (!AdsConfig.isPlacementAllowed(
      widget.placement,
      role: widget.role,
      hasCompletedOrder: widget.hasCompletedOrder,
    )) {
      return;
    }
    if (!await AdsService.canRequestAds()) return;
    if (!mounted) return;

    final width = MediaQuery.sizeOf(context).width.truncate();
    if (width <= 0) return;

    try {
      final size = await AdSize.getLargeAnchoredAdaptiveBannerAdSize(width);
      if (!mounted || size == null) return;

      final bannerAd = BannerAd(
        adUnitId: AdsConfig.bannerUnitId(),
        size: size,
        request: const AdRequest(),
        listener: BannerAdListener(
          onAdLoaded: (_) {
            if (mounted) setState(() => _loaded = true);
          },
          onAdFailedToLoad: (ad, _) => ad.dispose(),
        ),
      );
      _bannerAd = bannerAd;
      await bannerAd.load();
    } catch (_) {
      // Network, consent, and unavailable SDK failures leave no empty gap.
    }
  }

  @override
  void dispose() {
    _bannerAd?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!AdsConfig.isPlacementAllowed(
          widget.placement,
          role: widget.role,
          hasCompletedOrder: widget.hasCompletedOrder,
        ) ||
        !_loaded ||
        _bannerAd == null) {
      return const SizedBox.shrink();
    }

    return Semantics(
      container: true,
      label: 'Iklan',
      child: Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Center(
          child: SizedBox(
            width: _bannerAd!.size.width.toDouble(),
            height: _bannerAd!.size.height.toDouble(),
            child: AdWidget(ad: _bannerAd!),
          ),
        ),
      ),
    );
  }
}
