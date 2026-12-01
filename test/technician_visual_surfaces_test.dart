import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goban/core/theme/app_theme.dart';
import 'package:goban/features/technician/screens/verification_pending_screen.dart';

Widget _app({bool disableAnimations = false}) => MaterialApp(
      theme: AppTheme.lightTheme,
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: disableAnimations),
        child: const VerificationPendingScreen(),
      ),
    );

void main() {
  testWidgets(
      'verification pending screen exposes its review state semantically',
      (WidgetTester tester) async {
    await tester.pumpWidget(_app());

    expect(
        find.bySemanticsLabel('Pendaftaran sedang ditinjau'), findsOneWidget);
    expect(find.text('Menunggu Verifikasi'), findsOneWidget);
    expect(find.text('Yang kami tinjau'), findsOneWidget);
    expect(find.text('SIM dan STNK'), findsOneWidget);
  });

  testWidgets('verification feedback disables motion when requested',
      (WidgetTester tester) async {
    await tester.pumpWidget(_app(disableAnimations: true));

    expect(tester.widget<AnimatedScale>(find.byType(AnimatedScale)).duration,
        Duration.zero);
  });
}
