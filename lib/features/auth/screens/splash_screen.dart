import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/shimmer_loading.dart';
import '../../../models/user_model.dart';
import '../../../services/onboarding_service.dart';
import '../bloc/auth_bloc.dart';
import '../bloc/auth_event.dart';
import '../bloc/auth_state.dart';
import '../widgets/auth_brand_mark.dart';

/// Short bootstrap while local session and first-use state are restored.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, this.landingRouteFor});

  final Future<String> Function(UserModel user)? landingRouteFor;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    context.read<AuthBloc>().add(const AuthCheckRequested());
  }

  Future<void> _routeUnauthenticated() async {
    final completed = await OnboardingService().isCompleted;
    if (mounted) context.go(completed ? Routes.login : Routes.onboarding);
  }

  Future<void> _routeAuthenticated(UserModel user) async {
    final route =
        await (widget.landingRouteFor ?? AppRouter.resolveLandingRoute)(user);
    if (mounted) context.go(route);
  }

  @override
  Widget build(BuildContext context) {
    final brandMark = AppMotion.prefersReducedMotion(context)
        ? const AuthBrandMark(size: 136)
        : const _SplashAnimation();

    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: BlocListener<AuthBloc, AuthState>(
        listener: (context, state) {
          if (state is AuthAuthenticated) {
            _routeAuthenticated(state.user);
          }
          if (state is AuthUnauthenticated || state is AuthError) {
            _routeUnauthenticated();
          }
        },
        child: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.page),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  brandMark,
                  const SizedBox(height: AppSpacing.large),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'GO-BAN',
                        style:
                            Theme.of(context).textTheme.headlineLarge?.copyWith(
                                  color: AppColors.greenDark,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.5,
                                ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: AppColors.accentOrange,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xSmall),
                  Text(
                    'Bantuan tambal ban & servis motor terdekat',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppColors.inkMuted,
                        ),
                  ),
                  const SizedBox(height: AppSpacing.xLarge),
                  const SizedBox(width: 144, child: ShimmerLoading(height: 10)),
                  const SizedBox(height: AppSpacing.small),
                  const SizedBox(width: 88, child: ShimmerLoading(height: 10)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SplashAnimation extends StatelessWidget {
  const _SplashAnimation();

  static const _size = 148.0;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: _size,
      height: _size,
      child: ClipRect(
        child: Transform.scale(
          scale: 1.35,
          child: Image.asset(
            'assets/goban_anim_style3_orbitrotate.gif',
            fit: BoxFit.contain,
            filterQuality: FilterQuality.high,
          ),
        ),
      ),
    );
  }
}
