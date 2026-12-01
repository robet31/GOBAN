import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goban/features/auth/bloc/auth_bloc.dart';
import 'package:goban/features/auth/screens/splash_screen.dart';
import 'package:goban/features/auth/widgets/auth_brand_mark.dart';
import 'package:goban/models/user_model.dart';
import 'package:goban/services/auth_service.dart';

void main() {
  testWidgets('splash displays the orbit GIF when motion is enabled',
      (WidgetTester tester) async {
    final authBloc = AuthBloc(authService: _PendingAuthService());

    await tester.pumpWidget(_splashApp(authBloc));

    final splashImage = find.descendant(
      of: find.byType(SplashScreen),
      matching: find.byType(Image),
    );
    expect(splashImage, findsOneWidget);
    expect(
      (tester.widget<Image>(splashImage).image as AssetImage).assetName,
      'assets/goban_anim_style3_orbitrotate.gif',
    );
    expect(find.byType(ClipRect), findsOneWidget);
    expect(find.byType(AuthBrandMark), findsNothing);
  });

  testWidgets('splash displays the static brand mark when motion is disabled',
      (WidgetTester tester) async {
    final authBloc = AuthBloc(authService: _PendingAuthService());

    await tester.pumpWidget(_splashApp(authBloc, disableAnimations: true));

    expect(find.byType(AuthBrandMark), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(SplashScreen),
        matching: find.byType(Image),
      ),
      findsOneWidget,
    );
    expect(
      (tester.widget<Image>(find.byType(Image)).image as AssetImage).assetName,
      'assets/logo.png',
    );
    expect(find.byType(ClipRect), findsNothing);
  });
}

Widget _splashApp(AuthBloc authBloc, {bool disableAnimations = false}) {
  return BlocProvider.value(
    value: authBloc,
    child: MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: disableAnimations),
        child: const SplashScreen(),
      ),
    ),
  );
}

class _PendingAuthService extends AuthService {
  @override
  Future<UserModel?> tryAutoLogin() => Completer<UserModel?>().future;
}
