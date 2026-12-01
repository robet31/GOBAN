import 'package:flutter/material.dart';

/// Pulsing dot widget for online technician markers
class PulsingDot extends StatefulWidget {
  final double size;
  final Color color;
  final bool animate;

  const PulsingDot({
    super.key,
    required this.size,
    required this.color,
    this.animate = true,
  });

  @override
  State<PulsingDot> createState() => _PulsingDotState();
}

class _PulsingDotState extends State<PulsingDot>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  late Animation<double> _opacityAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);

    _scaleAnimation = Tween<double>(begin: 0.8, end: 1.2).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
    _opacityAnimation = Tween<double>(begin: 0.4, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (reduceMotion || !widget.animate) {
      return _dot(scale: 1, ringOpacity: 0);
    }
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return _dot(
            scale: _scaleAnimation.value,
            ringOpacity: _opacityAnimation.value * 0.3);
      },
    );
  }

  Widget _dot({required double scale, required double ringOpacity}) => Stack(
        alignment: Alignment.center,
        children: [
          if (ringOpacity > 0)
            Transform.scale(
              scale: scale * 1.5,
              child: Opacity(
                opacity: ringOpacity,
                child: Container(
                    width: widget.size,
                    height: widget.size,
                    decoration: BoxDecoration(
                        color: widget.color, shape: BoxShape.circle)),
              ),
            ),
          Transform.scale(
            scale: scale,
            child: Container(
              width: widget.size * 0.6,
              height: widget.size * 0.6,
              decoration: BoxDecoration(
                color: widget.color,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
              ),
            ),
          ),
        ],
      );
}
