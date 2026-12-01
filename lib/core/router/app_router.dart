import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'routes.dart';
import '../constants/enums.dart';
import '../../features/auth/bloc/auth_bloc.dart';
import '../../features/auth/bloc/auth_state.dart';
import '../../features/auth/screens/splash_screen.dart';
import '../../features/auth/screens/login_screen.dart';
import '../../features/auth/screens/register_screen.dart';
import '../../features/auth/screens/onboarding_screen.dart';
import '../../services/onboarding_service.dart';
import '../../features/map/screens/map_screen.dart';
import '../../features/orders/screens/order_history_screen.dart';
import '../../features/orders/screens/create_order_screen.dart';
import '../../features/orders/screens/order_tracking_screen.dart';
import '../../features/orders/screens/payment_screen.dart';
import '../../features/profile/screens/profile_screen.dart';
import '../../features/technician/screens/technician_dashboard.dart';
import '../../features/technician/screens/technician_register_screen.dart';
import '../../features/technician/screens/verification_pending_screen.dart';
import '../../features/locations/screens/add_location_screen.dart';
import '../../features/chat/screens/chat_screen.dart';
import '../../features/admin/screens/admin_dashboard.dart';
import '../../features/admin/screens/verify_technicians_screen.dart';
import '../../features/admin/screens/moderate_locations_screen.dart';
import '../../models/technician_profile.dart';
import '../../models/user_model.dart';
import '../../services/database_service.dart';
import '../widgets/app_bottom_nav.dart';

typedef TechnicianVerificationLookup = Future<bool> Function(String userId);

/// GoRouter configuration with role-based redirects
class AppRouter {
  final AuthBloc authBloc;
  final String initialLocation;

  AppRouter({required this.authBloc, this.initialLocation = Routes.splash});

  late final _authRefresh = _AuthBlocRefreshNotifier(authBloc);

  late final GoRouter router = GoRouter(
    initialLocation: initialLocation,
    debugLogDiagnostics: true,
    refreshListenable: _authRefresh,
    redirect: _redirect,
    routes: [
      // Splash
      GoRoute(
        path: Routes.splash,
        builder: (context, state) => const SplashScreen(),
      ),
      // Auth routes
      GoRoute(
        path: Routes.login,
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: Routes.register,
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        path: Routes.onboarding,
        builder: (context, state) => OnboardingScreen(
          onComplete: () async {
            await OnboardingService().complete();
            if (context.mounted) context.go(Routes.login);
          },
        ),
      ),
      // Customer shell with bottom nav
      ShellRoute(
        builder: (context, state, child) {
          return _CustomerShell(location: state.uri.path, child: child);
        },
        routes: [
          GoRoute(
            path: Routes.home,
            builder: (context, state) => const MapScreen(),
          ),
          GoRoute(
            path: Routes.orders,
            builder: (context, state) {
              final authState = context.read<AuthBloc>().state;
              if (authState is AuthAuthenticated) {
                return OrderHistoryScreen(
                  userId: authState.user.id,
                  role: authState.user.role,
                );
              }
              return const SizedBox.shrink();
            },
          ),
          GoRoute(
            path: Routes.profile,
            builder: (context, state) => const ProfileScreen(),
          ),
        ],
      ),
      // Technician routes
      GoRoute(
        path: Routes.technicianDashboard,
        builder: (context, state) => const TechnicianDashboard(),
      ),
      GoRoute(
        path: Routes.technicianRegister,
        builder: (context, state) => const TechnicianRegisterScreen(),
      ),
      // Admin dashboard
      GoRoute(
        path: Routes.adminDashboard,
        builder: (context, state) => const AdminDashboardScreen(),
      ),
      // UGC Locations
      GoRoute(
        path: Routes.addLocation,
        builder: (context, state) => const AddLocationScreen(),
      ),
      // Order creation
      GoRoute(
        path: Routes.createOrder,
        builder: (context, state) {
          final technician = state.extra as TechnicianProfile?;
          return CreateOrderScreen(technician: technician);
        },
      ),
      // Order tracking
      GoRoute(
        path: Routes.orderTracking,
        builder: (context, state) {
          final orderId = state.pathParameters['orderId']!;
          return OrderTrackingScreen(orderId: orderId);
        },
      ),
      // Payment
      GoRoute(
        path: Routes.payment,
        builder: (context, state) {
          final orderId = state.pathParameters['orderId']!;
          return PaymentScreen(orderId: orderId);
        },
      ),
      // Chat
      GoRoute(
        path: Routes.chat,
        builder: (context, state) {
          final orderId = state.pathParameters['orderId']!;
          final currentUserId = state.extra as String? ?? '';
          return ChatScreen(orderId: orderId, currentUserId: currentUserId);
        },
      ),
      // Technician verification pending
      GoRoute(
        path: Routes.verificationPending,
        builder: (context, state) => const VerificationPendingScreen(),
      ),
      // Admin sub-screens
      GoRoute(
        path: Routes.adminVerifyTechnicians,
        builder: (context, state) => const VerifyTechniciansScreen(),
      ),
      GoRoute(
        path: Routes.adminModerateLocations,
        builder: (context, state) => const ModerateLocationsScreen(),
      ),
    ],
  );

  void dispose() {
    router.dispose();
    _authRefresh.dispose();
  }

  String? _redirect(BuildContext context, GoRouterState state) {
    return redirectFor(authState: authBloc.state, path: state.uri.path);
  }

  /// Resolves the authorized destination before a route is built.
  static String? redirectFor({
    required AuthState authState,
    required String path,
  }) {
    final isOnAuthPage = _isAuthRoute(path);

    if (authState is AuthUnauthenticated && !isOnAuthPage) {
      return Routes.login;
    }

    if (authState is AuthAuthenticated && isOnAuthPage) {
      return _landingRouteFor(authState.user.role);
    }

    if (authState is AuthAuthenticated &&
        !_canAccess(path, authState.user.role)) {
      return _landingRouteFor(authState.user.role);
    }

    return null;
  }

  /// Resolves an authenticated user's first destination without making the
  /// synchronous GoRouter redirect wait for local storage.
  static Future<String> resolveLandingRoute(
    UserModel user, {
    TechnicianVerificationLookup? technicianVerificationLookup,
  }) async {
    if (user.role != UserRole.technician) {
      return _landingRouteFor(user.role);
    }

    try {
      final isVerified = await (technicianVerificationLookup ??
          _lookupTechnicianVerification)(user.id);
      return isVerified
          ? Routes.technicianDashboard
          : Routes.verificationPending;
    } catch (_) {
      // An unavailable or malformed local profile must not grant dashboard access.
      return Routes.verificationPending;
    }
  }

  static Future<bool> _lookupTechnicianVerification(String userId) async {
    final profiles = await DatabaseService.instance.query(
      'SELECT is_verified FROM technician_profiles WHERE id = ? LIMIT 1',
      [userId],
    );
    return profiles.isNotEmpty && profiles.first['is_verified'] == 1;
  }

  static bool _isAuthRoute(String path) {
    return path == Routes.login ||
        path == Routes.register ||
        path == Routes.onboarding ||
        path == Routes.splash;
  }

  static String _landingRouteFor(UserRole role) {
    switch (role) {
      case UserRole.customer:
        return Routes.home;
      case UserRole.technician:
        return Routes.technicianDashboard;
      case UserRole.admin:
        return Routes.adminDashboard;
    }
  }

  static bool _canAccess(String path, UserRole role) {
    if (path.startsWith('/admin')) return role == UserRole.admin;
    if (path.startsWith('/technician')) {
      return role == UserRole.technician ||
          (role == UserRole.customer && path == Routes.technicianRegister);
    }

    // Customer flows include the customer shell, orders, and profile pages.
    if (path.startsWith('/home') || path.startsWith('/profile')) {
      return role == UserRole.customer;
    }

    if (path == Routes.createOrder) {
      return role == UserRole.customer;
    }

    if (path.startsWith('/order')) {
      return role == UserRole.customer || role == UserRole.technician;
    }

    // Location suggestions and order chat are shared by customers and technicians.
    if (path.startsWith('/locations') || path.startsWith('/chat')) {
      return role != UserRole.admin;
    }

    return true;
  }
}

class _AuthBlocRefreshNotifier extends ChangeNotifier {
  _AuthBlocRefreshNotifier(AuthBloc authBloc) {
    _subscription = authBloc.stream.listen((_) => notifyListeners());
  }

  late final StreamSubscription<AuthState> _subscription;

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}

/// Customer shell with bottom navigation
class _CustomerShell extends StatefulWidget {
  final Widget child;
  final String location;

  const _CustomerShell({required this.child, required this.location});

  @override
  State<_CustomerShell> createState() => _CustomerShellState();
}

class _CustomerShellState extends State<_CustomerShell> {
  static const _routes = [Routes.home, Routes.orders, Routes.profile];

  int get _currentIndex {
    if (widget.location.startsWith(Routes.orders)) return 1;
    if (widget.location.startsWith(Routes.profile)) return 2;
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 720;
        if (isWide) {
          return Scaffold(
            body: Row(
              children: [
                NavigationRail(
                  selectedIndex: _currentIndex,
                  onDestinationSelected: (index) => context.go(_routes[index]),
                  labelType: NavigationRailLabelType.all,
                  destinations: const [
                    NavigationRailDestination(
                      icon: Icon(Icons.map_outlined),
                      selectedIcon: Icon(Icons.map),
                      label: Text('Peta'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.receipt_long_outlined),
                      selectedIcon: Icon(Icons.receipt_long),
                      label: Text('Pesanan'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.person_outline),
                      selectedIcon: Icon(Icons.person),
                      label: Text('Profil'),
                    ),
                  ],
                ),
                const VerticalDivider(width: 1),
                Expanded(child: widget.child),
              ],
            ),
          );
        }

        return Scaffold(
          body: widget.child,
          bottomNavigationBar: AppBottomNav(
            currentIndex: _currentIndex,
            onTap: (index) {
              context.go(_routes[index]);
            },
          ),
        );
      },
    );
  }
}
