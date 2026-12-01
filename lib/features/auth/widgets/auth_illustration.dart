import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

enum AuthIllustrationKind { map, technician, receipt }

/// A lightweight, original line illustration for onboarding pages.
class AuthIllustration extends StatelessWidget {
  const AuthIllustration({super.key, required this.kind});

  final AuthIllustrationKind kind;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: switch (kind) {
        AuthIllustrationKind.map => 'Ilustrasi peta dan kendaraan',
        AuthIllustrationKind.technician => 'Ilustrasi teknisi',
        AuthIllustrationKind.receipt => 'Ilustrasi biaya servis',
      },
      image: true,
      child: ExcludeSemantics(
        child: AspectRatio(
          aspectRatio: 1.25,
          child: CustomPaint(painter: _AuthIllustrationPainter(kind)),
        ),
      ),
    );
  }
}

class _AuthIllustrationPainter extends CustomPainter {
  _AuthIllustrationPainter(this.kind);

  final AuthIllustrationKind kind;

  Paint get _ink => Paint()
    ..color = AppColors.ink
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  @override
  void paint(Canvas canvas, Size size) {
    final orange = Paint()..color = AppColors.actionPrimary;
    final muted = Paint()..color = AppColors.surfaceMuted;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(20)),
      muted,
    );
    switch (kind) {
      case AuthIllustrationKind.map:
        _paintMap(canvas, size, orange);
      case AuthIllustrationKind.technician:
        _paintTechnician(canvas, size, orange);
      case AuthIllustrationKind.receipt:
        _paintReceipt(canvas, size, orange);
    }
  }

  void _paintMap(Canvas canvas, Size s, Paint orange) {
    final map = Path()
      ..moveTo(s.width * .15, s.height * .24)
      ..lineTo(s.width * .43, s.height * .16)
      ..lineTo(s.width * .66, s.height * .28)
      ..lineTo(s.width * .86, s.height * .18)
      ..lineTo(s.width * .84, s.height * .76)
      ..lineTo(s.width * .61, s.height * .84)
      ..lineTo(s.width * .38, s.height * .72)
      ..lineTo(s.width * .16, s.height * .82)
      ..close();
    canvas.drawPath(map, _ink);
    canvas.drawLine(Offset(s.width * .43, s.height * .16),
        Offset(s.width * .38, s.height * .72), _ink);
    canvas.drawLine(Offset(s.width * .66, s.height * .28),
        Offset(s.width * .61, s.height * .84), _ink);
    canvas.drawCircle(
        Offset(s.width * .64, s.height * .44), s.width * .075, orange);
    canvas.drawCircle(
        Offset(s.width * .64, s.height * .44), s.width * .075, _ink);
    canvas.drawCircle(Offset(s.width * .64, s.height * .44), s.width * .023,
        Paint()..color = AppColors.ink);
    _vehicle(canvas, s, Offset(s.width * .25, s.height * .52));
  }

  void _paintTechnician(Canvas canvas, Size s, Paint orange) {
    canvas.drawCircle(
        Offset(s.width * .48, s.height * .28), s.width * .1, orange);
    canvas.drawCircle(
        Offset(s.width * .48, s.height * .28), s.width * .1, _ink);
    canvas.drawLine(Offset(s.width * .48, s.height * .38),
        Offset(s.width * .48, s.height * .62), _ink);
    canvas.drawLine(Offset(s.width * .28, s.height * .50),
        Offset(s.width * .68, s.height * .48), _ink);
    canvas.drawLine(Offset(s.width * .48, s.height * .62),
        Offset(s.width * .32, s.height * .80), _ink);
    canvas.drawLine(Offset(s.width * .48, s.height * .62),
        Offset(s.width * .66, s.height * .80), _ink);
    canvas.drawCircle(
        Offset(s.width * .76, s.height * .43), s.width * .1, orange);
    canvas.drawCircle(
        Offset(s.width * .76, s.height * .43), s.width * .1, _ink);
    canvas.drawLine(Offset(s.width * .72, s.height * .39),
        Offset(s.width * .80, s.height * .47), _ink);
    canvas.drawLine(Offset(s.width * .80, s.height * .39),
        Offset(s.width * .72, s.height * .47), _ink);
    _vehicle(canvas, s, Offset(s.width * .11, s.height * .72));
  }

  void _paintReceipt(Canvas canvas, Size s, Paint orange) {
    final receipt = RRect.fromRectAndRadius(
      Rect.fromLTWH(
          s.width * .29, s.height * .14, s.width * .42, s.height * .68),
      const Radius.circular(12),
    );
    canvas.drawRRect(receipt, Paint()..color = AppColors.canvas);
    canvas.drawRRect(receipt, _ink);
    for (var index = 0; index < 3; index++) {
      final y = s.height * (.31 + index * .13);
      canvas.drawLine(Offset(s.width * .38, y), Offset(s.width * .62, y), _ink);
    }
    canvas.drawCircle(
        Offset(s.width * .61, s.height * .68), s.width * .08, orange);
    canvas.drawCircle(
        Offset(s.width * .61, s.height * .68), s.width * .08, _ink);
    canvas.drawLine(Offset(s.width * .57, s.height * .68),
        Offset(s.width * .60, s.height * .71), _ink);
    canvas.drawLine(Offset(s.width * .60, s.height * .71),
        Offset(s.width * .66, s.height * .64), _ink);
  }

  void _vehicle(Canvas canvas, Size s, Offset origin) {
    final body = RRect.fromRectAndRadius(
      Rect.fromLTWH(origin.dx, origin.dy, s.width * .25, s.height * .1),
      Radius.circular(s.width * .035),
    );
    canvas.drawRRect(body, _ink);
    canvas.drawCircle(
        Offset(origin.dx + s.width * .06, origin.dy + s.height * .13),
        s.width * .035,
        _ink);
    canvas.drawCircle(
        Offset(origin.dx + s.width * .20, origin.dy + s.height * .13),
        s.width * .035,
        _ink);
  }

  @override
  bool shouldRepaint(covariant _AuthIllustrationPainter oldDelegate) => false;
}
