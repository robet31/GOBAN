import 'package:flutter/material.dart';

import '../theme/app_motion.dart';

/// All 16 canonical poses of the BanGo mascot.
enum BanGoPose {
  wave,
  thumbsUp,
  pointing,
  thinking,
  withWrench,
  withTire,
  ridingScooter,
  phoneMap,
  presenting,
  celebrating,
  apologizing,
  assistingRider,
  waitingToolbag,
  inspectingEngine,
  checklist,
  ridingDelivery,
}

extension BanGoPoseAssets on BanGoPose {
  String get fileName => switch (this) {
        BanGoPose.wave => 'bango_wave',
        BanGoPose.thumbsUp => 'bango_thumbs_up',
        BanGoPose.pointing => 'bango_pointing',
        BanGoPose.thinking => 'bango_thinking',
        BanGoPose.withWrench => 'bango_with_wrench',
        BanGoPose.withTire => 'bango_with_tire',
        BanGoPose.ridingScooter => 'bango_riding_scooter',
        BanGoPose.phoneMap => 'bango_phone_map',
        BanGoPose.presenting => 'bango_presenting',
        BanGoPose.celebrating => 'bango_celebrating',
        BanGoPose.apologizing => 'bango_apologizing',
        BanGoPose.assistingRider => 'bango_assisting_rider',
        BanGoPose.waitingToolbag => 'bango_waiting_toolbag',
        BanGoPose.inspectingEngine => 'bango_inspecting_engine',
        BanGoPose.checklist => 'bango_checklist',
        BanGoPose.ridingDelivery => 'bango_riding_delivery',
      };

  String get png => 'assets/mascot/$fileName.png';
  String get gif => 'assets/mascot/animated/$fileName.gif';

  String get semanticLabel => switch (this) {
        BanGoPose.wave => 'BanGo menyapa',
        BanGoPose.thumbsUp => 'BanGo memberi tanda siap',
        BanGoPose.pointing => 'BanGo memberi petunjuk',
        BanGoPose.thinking => 'BanGo sedang berpikir',
        BanGoPose.withWrench => 'BanGo membawa kunci bengkel',
        BanGoPose.withTire => 'BanGo membawa ban',
        BanGoPose.ridingScooter => 'BanGo mengendarai skuter',
        BanGoPose.phoneMap => 'BanGo menunjukkan peta',
        BanGoPose.presenting => 'BanGo menjelaskan layanan',
        BanGoPose.celebrating => 'BanGo merayakan keberhasilan',
        BanGoPose.apologizing => 'BanGo meminta maaf',
        BanGoPose.assistingRider => 'BanGo membantu pengendara',
        BanGoPose.waitingToolbag => 'BanGo menunggu verifikasi',
        BanGoPose.inspectingEngine => 'BanGo memeriksa mesin',
        BanGoPose.checklist => 'BanGo memeriksa dokumen',
        BanGoPose.ridingDelivery => 'BanGo berkendara',
      };
}

/// Renders the BanGo mascot with animated GIF + static PNG fallback for
/// reduced-motion accessibility or asset fallback.
class BanGoMascot extends StatelessWidget {
  const BanGoMascot({
    super.key,
    required this.pose,
    this.width,
    this.height,
    this.animated = true,
    this.disableAnimation = false,
    this.fit = BoxFit.contain,
  });

  final BanGoPose pose;
  final double? width;
  final double? height;
  final bool animated;
  final bool disableAnimation;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final useGif = animated &&
        !disableAnimation &&
        !AppMotion.prefersReducedMotion(context);
    return Semantics(
      image: true,
      label: pose.semanticLabel,
      child: Image.asset(
        useGif ? pose.gif : pose.png,
        width: width,
        height: height,
        fit: fit,
        excludeFromSemantics: true,
        errorBuilder: (_, __, ___) => Image.asset(
          pose.png,
          width: width,
          height: height,
          fit: fit,
          excludeFromSemantics: true,
          errorBuilder: (_, __, ___) => const SizedBox.shrink(),
        ),
      ),
    );
  }
}

/// Decorative celebration GIF (never used as payment confirmation proof).
class BanGoGiftAnimation extends StatelessWidget {
  const BanGoGiftAnimation({
    super.key,
    this.width = 180,
    this.disableAnimation = false,
  });

  final double width;
  final bool disableAnimation;

  @override
  Widget build(BuildContext context) {
    if (disableAnimation || AppMotion.prefersReducedMotion(context)) {
      return BanGoMascot(
        pose: BanGoPose.celebrating,
        width: width,
        animated: false,
      );
    }
    return Semantics(
      image: true,
      label: 'Animasi BanGo merayakan penyelesaian',
      child: Image.asset(
        'assets/animations/bango_gift_reveal.gif',
        width: width,
        fit: BoxFit.contain,
        excludeFromSemantics: true,
        errorBuilder: (_, __, ___) => BanGoMascot(
          pose: BanGoPose.celebrating,
          width: width,
          animated: false,
        ),
      ),
    );
  }
}
