import 'package:flutter/material.dart';

/// Motion defaults that honor the platform reduced-motion preference.
class AppMotion {
  AppMotion._();

  static const Duration quick = Duration(milliseconds: 160);
  static const Duration standard = Duration(milliseconds: 240);
  static const Duration deliberate = Duration(milliseconds: 360);

  static const Curve standardCurve = Curves.easeOutCubic;

  static bool prefersReducedMotion(BuildContext context) {
    return MediaQuery.maybeOf(context)?.disableAnimations ?? false;
  }

  static Duration durationFor(BuildContext context, Duration duration) {
    return prefersReducedMotion(context) ? Duration.zero : duration;
  }

  static Curve curveFor(BuildContext context, Curve curve) {
    return prefersReducedMotion(context) ? Curves.linear : curve;
  }
}
