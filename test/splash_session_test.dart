import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:goban/core/constants/enums.dart';
import 'package:goban/core/router/routes.dart';
import 'package:goban/features/auth/bloc/auth_bloc.dart';
import 'package:goban/features/auth/screens/splash_screen.dart';
import 'package:goban/models/user_model.dart';
import 'package:goban/services/auth_service.dart';

void main() {
  for (final scenario in _scenarios) {
    testWidgets('restored ${scenario.role.name} session leaves splash',
        (tester) async {
      final authBloc = AuthBloc(
        authService: _RestoredSessionService(_user(scenario.role)),
      );
      final router = GoRouter(
        initialLocation: Routes.splash,
        routes: [
          GoRoute(
            path: Routes.splash,
            builder: (_, __) => SplashScreen(
              landingRouteFor: (_) async => scenario.landingPath,
            ),
          ),
          GoRoute(
            path: scenario.landingPath,
            builder: (_, __) => Scaffold(body: Text(scenario.role.name)),
          ),
        ],
      );
      addTearDown(authBloc.close);
      addTearDown(router.dispose);

      await tester.pumpWidget(
        BlocProvider.value(
          value: authBloc,
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      expect(router.routerDelegate.currentConfiguration.uri.path,
          scenario.landingPath);
      expect(find.text(scenario.role.name), findsOneWidget);
    });
  }
}

final _scenarios = [
  const _SessionScenario(UserRole.customer, Routes.home),
  const _SessionScenario(UserRole.technician, Routes.verificationPending),
  const _SessionScenario(UserRole.technician, Routes.technicianDashboard),
  const _SessionScenario(UserRole.admin, Routes.adminDashboard),
];

class _SessionScenario {
  const _SessionScenario(this.role, this.landingPath);

  final UserRole role;
  final String landingPath;
}

UserModel _user(UserRole role) => UserModel(
      id: role.name,
      email: '${role.name}@example.com',
      fullName: role.name,
      role: role,
      createdAt: DateTime(2026),
    );

class _RestoredSessionService extends AuthService {
  _RestoredSessionService(this.user);

  final UserModel user;

  @override
  Future<UserModel?> tryAutoLogin() async => user;
}
