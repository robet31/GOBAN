import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goban/core/theme/app_theme.dart';
import 'package:goban/features/auth/bloc/auth_bloc.dart';
import 'package:goban/features/auth/screens/login_screen.dart';
import 'package:goban/features/auth/screens/onboarding_screen.dart';
import 'package:goban/features/auth/screens/register_screen.dart';
import 'package:goban/features/auth/widgets/auth_brand_mark.dart';

Widget _app(Widget child, {bool disableAnimations = false}) {
  return BlocProvider(
    create: (_) => AuthBloc(),
    child: MaterialApp(
      theme: AppTheme.lightTheme,
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: disableAnimations),
        child: child,
      ),
    ),
  );
}

void main() {
  testWidgets('onboarding advances through all three pages and completes',
      (WidgetTester tester) async {
    var completed = false;
    await tester.pumpWidget(
        _app(OnboardingScreen(onComplete: () async => completed = true)));

    expect(find.text('Temukan teknisi di sekitar'), findsOneWidget);
    await tester.tap(find.text('Lanjut'));
    await tester.pumpAndSettle();
    expect(find.text('Pesan layanan motor'), findsOneWidget);
    await tester.tap(find.text('Lanjut'));
    await tester.pumpAndSettle();
    expect(find.text('Pantau status pesanan'), findsOneWidget);
    await tester.tap(find.text('Mulai'));
    await tester.pump();

    expect(completed, isTrue);
  });

  testWidgets('onboarding disables entry and page motion when requested',
      (WidgetTester tester) async {
    await tester
        .pumpWidget(_app(const OnboardingScreen(), disableAnimations: true));

    expect(
        tester.widget<AnimatedSlide>(find.byType(AnimatedSlide).first).duration,
        Duration.zero);
    expect(
        tester
            .widget<AnimatedOpacity>(find.byType(AnimatedOpacity).first)
            .duration,
        Duration.zero);
    await tester.tap(find.text('Lanjut'));
    await tester.pump();
    expect(
        tester
            .widget<AnimatedContainer>(find.byType(AnimatedContainer).first)
            .duration,
        Duration.zero);
  });

  testWidgets('login keeps outline fields accessible and validates input',
      (WidgetTester tester) async {
    await tester.pumpWidget(_app(const LoginScreen()));

    expect(find.byType(TextFormField), findsNWidgets(2));
    await tester.tap(find.text('Masuk').first);
    await tester.pump();
    expect(find.text('Email wajib diisi'), findsOneWidget);
    expect(find.text('Password wajib diisi'), findsOneWidget);

    await tester.enterText(
        find.byType(TextFormField).at(0), 'user@example.com');
    await tester.enterText(find.byType(TextFormField).at(1), 'rahasia');
    expect(
        tester
            .widget<TextFormField>(find.byType(TextFormField).at(0))
            .controller
            ?.text,
        'user@example.com');
    expect(tester.widget<TextField>(find.byType(TextField).at(1)).obscureText,
        isTrue);
    await tester.tap(find.byTooltip('Tampilkan password'));
    await tester.pump();
    expect(tester.widget<TextField>(find.byType(TextField).at(1)).obscureText,
        isFalse);
  });

  testWidgets('login renders the supplied Goban logo asset',
      (WidgetTester tester) async {
    await tester.pumpWidget(_app(const LoginScreen()));

    final logo = find.descendant(
      of: find.byType(AuthBrandMark),
      matching: find.byType(Image),
    );
    expect(logo, findsOneWidget);
    expect(
      (tester.widget<Image>(logo).image as AssetImage).assetName,
      'assets/logo.png',
    );
  });

  testWidgets('register exposes all inputs and selects the technician role',
      (WidgetTester tester) async {
    await tester.pumpWidget(_app(const RegisterScreen()));

    expect(find.byType(TextFormField), findsNWidgets(5));
    final technician = find.bySemanticsLabel('Teknisi');
    expect(tester.getSemantics(technician).flagsCollection.isSelected,
        Tristate.isFalse);
    await tester.tap(technician);
    await tester.pump();
    expect(tester.getSemantics(technician).flagsCollection.isSelected,
        Tristate.isTrue);

    await tester.enterText(find.byType(TextFormField).at(0), 'Budi Mekanik');
    await tester.enterText(
        find.byType(TextFormField).at(1), 'budi@example.com');
    await tester.enterText(find.byType(TextFormField).at(3), 'rahasia');
    await tester.enterText(find.byType(TextFormField).at(4), 'rahasia');
    expect(find.text('Budi Mekanik'), findsOneWidget);
    expect(find.text('budi@example.com'), findsOneWidget);
  });
}
