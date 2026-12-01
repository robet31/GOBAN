import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/bango_mascot.dart';
import '../../../core/widgets/outlined_surface.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../services/database_service.dart';
import '../../auth/bloc/auth_bloc.dart';
import '../../auth/bloc/auth_event.dart';
import '../../auth/bloc/auth_state.dart';

/// Screen shown after technician submits registration, waiting for admin verification.
class VerificationPendingScreen extends StatefulWidget {
  const VerificationPendingScreen({super.key});

  @override
  State<VerificationPendingScreen> createState() =>
      _VerificationPendingScreenState();
}

class _VerificationPendingScreenState extends State<VerificationPendingScreen> {
  bool _showFeedback = false;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    _showFeedback = true;
  }

  Future<void> _checkStatus() async {
    final authState = context.read<AuthBloc>().state;
    if (authState is! AuthAuthenticated) return;
    setState(() => _checking = true);
    try {
      final rows = await DatabaseService.instance.query(
        'SELECT is_verified FROM technician_profiles WHERE id = ? LIMIT 1',
        [authState.user.id],
      );
      if (!mounted) return;
      if (rows.isNotEmpty && rows.first['is_verified'] == 1) {
        context.go(Routes.technicianDashboard);
        return;
      }
      if (rows.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Profil bengkel belum ditemukan atau ditolak. Silakan daftar ulang.',
            ),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Pendaftaran Anda masih menunggu tinjauan admin.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        title: const Text('Verifikasi Teknisi'),
        actions: [
          IconButton(
            tooltip: 'Keluar',
            icon: const Icon(Icons.logout),
            onPressed: () {
              context.read<AuthBloc>().add(const AuthLogoutRequested());
              context.go(Routes.login);
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.page),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                children: [
                  AnimatedScale(
                    scale: _showFeedback ? 1 : .96,
                    duration:
                        AppMotion.durationFor(context, AppMotion.standard),
                    curve: AppMotion.curveFor(context, AppMotion.standardCurve),
                    child: Semantics(
                      label: 'Pendaftaran sedang ditinjau',
                      excludeSemantics: true,
                      child: const BanGoMascot(
                        pose: BanGoPose.waitingToolbag,
                        width: 170,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.medium),
                  const StatusPill(
                    label: 'Menunggu verifikasi',
                    color: AppColors.statusOrange,
                    icon: Icons.hourglass_top,
                  ),
                  const SizedBox(height: AppSpacing.medium),
                  Text(
                    'Menunggu Verifikasi',
                    style: Theme.of(context).textTheme.headlineMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.small),
                  Text(
                    'Admin akan memeriksa informasi toko dan dokumen yang Anda kirim sebelum Anda dapat menerima order.',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppColors.inkMuted,
                        ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.large),
                  OutlinedSurface(
                    padding: const EdgeInsets.all(AppSpacing.medium),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Yang kami tinjau',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        const SizedBox(height: AppSpacing.small),
                        _checkItem(context, 'Data diri dan KTP'),
                        _checkItem(context, 'SIM dan STNK'),
                        _checkItem(context, 'Informasi toko dan layanan'),
                        _checkItem(context, 'Kelayakan profil'),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.large),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _checking ? null : _checkStatus,
                      icon: _checking
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.refresh),
                      label: const Text('Cek Status Verifikasi'),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.small),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => context.push(Routes.technicianRegister),
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('Perbarui Pendaftaran'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _checkItem(BuildContext context, String text) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.small),
        child: Row(
          children: [
            const Icon(
              Icons.check_circle_outline,
              size: 18,
              color: AppColors.green,
            ),
            const SizedBox(width: AppSpacing.small),
            Expanded(
              child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
            ),
          ],
        ),
      );
}
