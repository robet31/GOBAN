import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goban/core/constants/enums.dart';
import 'package:goban/core/router/app_router.dart';
import 'package:goban/core/router/routes.dart';
import 'package:goban/features/auth/bloc/auth_bloc.dart';
import 'package:goban/features/auth/bloc/auth_event.dart';
import 'package:goban/features/auth/bloc/auth_state.dart';
import 'package:goban/models/user_model.dart';
import 'package:goban/services/auth_service.dart';

void main() {
  test('technician may access assigned-order routes but not customer shell',
      () {
    final technician = UserModel(
      id: 'technician-1',
      email: 'technician@example.com',
      fullName: 'Technician',
      role: UserRole.technician,
      createdAt: DateTime(2026),
    );

    expect(
      AppRouter.redirectFor(
        authState: AuthAuthenticated(technician),
        path: Routes.orderTrackingPath('order-1'),
      ),
      isNull,
    );
    expect(
      AppRouter.redirectFor(
        authState: AuthAuthenticated(technician),
        path: Routes.home,
      ),
      Routes.technicianDashboard,
    );
  });

  testWidgets('auth logout immediately redirects a protected route to login',
      (tester) async {
    final logout = Completer<void>();
    final authBloc = AuthBloc(
      authService: _DelayedLogoutService(_customer, logout),
    );
    final appRouter = AppRouter(
      authBloc: authBloc,
      initialLocation: Routes.profile,
    );
    addTearDown(authBloc.close);
    addTearDown(appRouter.dispose);

    await tester.pumpWidget(
      BlocProvider.value(
        value: authBloc,
        child: MaterialApp.router(routerConfig: appRouter.router),
      ),
    );
    authBloc.add(const AuthCheckRequested());
    await authBloc.stream.firstWhere((state) => state is AuthAuthenticated);
    await tester.pump();
    expect(
      appRouter.router.routerDelegate.currentConfiguration.uri.path,
      Routes.profile,
    );

    authBloc.add(const AuthLogoutRequested());
    await tester.pump();

    expect(authBloc.state, isA<AuthUnauthenticated>());
    expect(
      appRouter.router.routerDelegate.currentConfiguration.uri.path,
      Routes.login,
    );
    logout.complete();
  });
}

final _customer = UserModel(
  id: 'customer-1',
  email: 'customer@example.com',
  fullName: 'Customer',
  role: UserRole.customer,
  createdAt: DateTime(2026),
);

class _DelayedLogoutService extends AuthService {
  _DelayedLogoutService(this.user, this.logoutCompleter);

  final UserModel user;
  final Completer<void> logoutCompleter;

  @override
  Future<UserModel?> tryAutoLogin() async => user;

  @override
  Future<void> logout() => logoutCompleter.future;
}
