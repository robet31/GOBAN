import 'package:flutter_test/flutter_test.dart';
import 'package:goban/core/constants/enums.dart';
import 'package:goban/core/router/app_router.dart';
import 'package:goban/core/router/routes.dart';
import 'package:goban/features/auth/bloc/auth_state.dart';
import 'package:goban/models/user_model.dart';

void main() {
  group('AppRouter role guards', () {
    group('technician landing', () {
      test('sends a technician with no profile to verification pending',
          () async {
        final route = await AppRouter.resolveLandingRoute(
          _user(UserRole.technician),
          technicianVerificationLookup: (_) async => false,
        );

        expect(route, Routes.verificationPending);
      });

      test('sends an unverified technician to verification pending', () async {
        final route = await AppRouter.resolveLandingRoute(
          _user(UserRole.technician),
          technicianVerificationLookup: (_) async => false,
        );

        expect(route, Routes.verificationPending);
      });

      test('keeps a newly registered unverified technician pending', () async {
        final route = await AppRouter.resolveLandingRoute(
          _user(UserRole.technician),
          technicianVerificationLookup: (_) async => false,
        );

        expect(route, Routes.verificationPending);
      });

      test('allows direct registration to navigate to verification pending',
          () {
        expect(
          AppRouter.redirectFor(
            authState: AuthAuthenticated(_user(UserRole.technician)),
            path: Routes.verificationPending,
          ),
          isNull,
        );
      });

      test('sends a verified technician to the dashboard', () async {
        final route = await AppRouter.resolveLandingRoute(
          _user(UserRole.technician),
          technicianVerificationLookup: (_) async => true,
        );

        expect(route, Routes.technicianDashboard);
      });

      test('keeps customer and admin landing routes unchanged', () async {
        expect(
          await AppRouter.resolveLandingRoute(_user(UserRole.customer)),
          Routes.home,
        );
        expect(
          await AppRouter.resolveLandingRoute(_user(UserRole.admin)),
          Routes.adminDashboard,
        );
      });

      test('fails safely to pending when profile lookup fails', () async {
        final route = await AppRouter.resolveLandingRoute(
          _user(UserRole.technician),
          technicianVerificationLookup: (_) async => throw StateError('db'),
        );

        expect(route, Routes.verificationPending);
      });
    });

    for (final scenario in _scenarios) {
      test('${scenario.role.name} is redirected away from forbidden routes',
          () {
        for (final forbiddenPath in scenario.forbiddenPaths) {
          expect(
            AppRouter.redirectFor(
              authState: AuthAuthenticated(_user(scenario.role)),
              path: forbiddenPath,
            ),
            scenario.landingPath,
            reason: '${scenario.role.name} accessed $forbiddenPath',
          );
        }
      });

      test('${scenario.role.name} can open its landing route', () {
        expect(
          AppRouter.redirectFor(
            authState: AuthAuthenticated(_user(scenario.role)),
            path: scenario.landingPath,
          ),
          isNull,
        );
      });
    }

    test('unauthenticated users are redirected to login', () {
      for (final protectedPath in [
        Routes.home,
        Routes.technicianDashboard,
        Routes.adminDashboard,
      ]) {
        expect(
          AppRouter.redirectFor(
            authState: const AuthUnauthenticated(),
            path: protectedPath,
          ),
          Routes.login,
        );
      }
    });

    test('allows a customer to apply as a technician only at registration', () {
      expect(
        AppRouter.redirectFor(
          authState: AuthAuthenticated(_user(UserRole.customer)),
          path: Routes.technicianRegister,
        ),
        isNull,
      );
      expect(
        AppRouter.redirectFor(
          authState: AuthAuthenticated(_user(UserRole.customer)),
          path: Routes.technicianDashboard,
        ),
        Routes.home,
      );
      expect(
        AppRouter.redirectFor(
          authState: AuthAuthenticated(_user(UserRole.customer)),
          path: Routes.verificationPending,
        ),
        Routes.home,
      );
    });

    test('continues to deny technician registration to an admin', () {
      expect(
        AppRouter.redirectFor(
          authState: AuthAuthenticated(_user(UserRole.admin)),
          path: Routes.technicianRegister,
        ),
        Routes.adminDashboard,
      );
    });

    test('allows only admins to open implemented moderation routes', () {
      const moderationRoutes = [
        Routes.adminVerifyTechnicians,
        Routes.adminModerateLocations,
      ];

      for (final path in moderationRoutes) {
        expect(
          AppRouter.redirectFor(
            authState: AuthAuthenticated(_user(UserRole.admin)),
            path: path,
          ),
          isNull,
          reason: 'admin should open $path',
        );
        expect(
          AppRouter.redirectFor(
            authState: AuthAuthenticated(_user(UserRole.customer)),
            path: path,
          ),
          Routes.home,
          reason: 'customer should not open $path',
        );
        expect(
          AppRouter.redirectFor(
            authState: AuthAuthenticated(_user(UserRole.technician)),
            path: path,
          ),
          Routes.technicianDashboard,
          reason: 'technician should not open $path',
        );
      }
    });
  });
}

final _scenarios = [
  const _RoleScenario(
    UserRole.customer,
    Routes.home,
    [
      Routes.technicianDashboard,
      Routes.adminDashboard,
      Routes.adminVerifyTechnicians,
    ],
  ),
  const _RoleScenario(
    UserRole.technician,
    Routes.technicianDashboard,
    [
      Routes.home,
      Routes.createOrder,
      Routes.adminDashboard,
      Routes.adminVerifyTechnicians,
    ],
  ),
  const _RoleScenario(
    UserRole.admin,
    Routes.adminDashboard,
    [
      Routes.home,
      Routes.createOrder,
      Routes.technicianDashboard,
      Routes.technicianRegister,
    ],
  ),
];

class _RoleScenario {
  const _RoleScenario(this.role, this.landingPath, this.forbiddenPaths);

  final UserRole role;
  final String landingPath;
  final List<String> forbiddenPaths;
}

UserModel _user(UserRole role) => UserModel(
      id: role.name,
      email: '${role.name}@example.com',
      fullName: role.name,
      role: role,
      createdAt: DateTime(2026),
    );
