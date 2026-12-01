import 'package:flutter/material.dart';

import '../../../core/constants/enums.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/bango_mascot.dart';
import '../../../core/widgets/error_screen.dart';
import '../../../core/widgets/outlined_surface.dart';
import '../../../core/widgets/state_panel.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../models/technician_profile.dart';
import '../../../services/database_service.dart';
import '../../../services/notification_service.dart';
import '../widgets/admin_shell.dart';

/// Admin screen to verify pending technician registrations.
class VerifyTechniciansScreen extends StatefulWidget {
  const VerifyTechniciansScreen({super.key});

  @override
  State<VerifyTechniciansScreen> createState() =>
      _VerifyTechniciansScreenState();
}

class _VerifyTechniciansScreenState extends State<VerifyTechniciansScreen> {
  List<Map<String, dynamic>> _pendingTechnicians = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadPending();
  }

  Future<void> _loadPending() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final results = await DatabaseService.instance.query(
        '''SELECT tp.*, u.full_name, u.email, u.phone
           FROM technician_profiles tp
           JOIN users u ON tp.id = u.id
           WHERE tp.is_verified = 0
           ORDER BY tp.created_at DESC''',
      );
      if (mounted) setState(() => _pendingTechnicians = results);
    } catch (_) {
      if (mounted) {
        setState(
            () => _error = 'Daftar verifikasi teknisi tidak dapat dimuat.');
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _approve(String techId, String shopName) async {
    await DatabaseService.instance.execute(
      'UPDATE technician_profiles SET is_verified = 1 WHERE id = ?',
      [techId],
    );
    await DatabaseService.instance.sync();
    await NotificationService().notifyTechnicianVerified(technicianId: techId);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$shopName disetujui dan siap menerima order.'),
          backgroundColor: AppColors.success,
        ),
      );
    }
    _loadPending();
  }

  Future<void> _confirmAndReject(String techId, String shopName) async {
    final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Tolak pendaftaran teknisi?'),
            content: Text(
              'Penolakan akan menghapus baris profil "$shopName" dari tabel teknisi dan tidak menyimpan alasan penolakan.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Batal'),
              ),
              ElevatedButton(
                style:
                    ElevatedButton.styleFrom(backgroundColor: AppColors.error),
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Hapus & Tolak'),
              ),
            ],
          ),
        ) ??
        false;
    if (!confirmed) return;

    await DatabaseService.instance.execute(
      'DELETE FROM technician_profiles WHERE id = ?',
      [techId],
    );
    await DatabaseService.instance.sync();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Profil $shopName ditolak dan dihapus.')),
      );
    }
    _loadPending();
  }

  void _previewDocument(String label, String url) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Dokumen $label'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420, maxHeight: 420),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.network(
              url,
              fit: BoxFit.contain,
              loadingBuilder: (context, child, progress) {
                if (progress == null) return child;
                return const SizedBox(
                  height: 180,
                  child: Center(child: CircularProgressIndicator()),
                );
              },
              errorBuilder: (_, __, ___) => const Padding(
                padding: EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.broken_image_outlined,
                        size: 40, color: AppColors.error),
                    SizedBox(height: 8),
                    Text('Gambar tidak dapat dimuat.'),
                  ],
                ),
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AdminShell(
      title: 'Verifikasi Teknisi',
      currentRoute: Routes.adminVerifyTechnicians,
      actions: [
        IconButton(
          tooltip: 'Muat ulang',
          icon: const Icon(Icons.refresh),
          onPressed: _loadPending,
        ),
      ],
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? ErrorScreen(message: _error!, onRetry: _loadPending)
              : _pendingTechnicians.isEmpty
                  ? const StatePanel(
                      title: 'Antrean teknisi kosong',
                      message:
                          'Tidak ada pendaftaran yang menunggu verifikasi.',
                      icon: Icons.check_circle_outline,
                      tone: StatePanelTone.success,
                      mascotPose: BanGoPose.thinking,
                    )
                  : Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 880),
                        child: RefreshIndicator(
                          onRefresh: _loadPending,
                          child: ListView.builder(
                            padding: const EdgeInsets.all(AppSpacing.medium),
                            itemCount: _pendingTechnicians.length,
                            itemBuilder: (context, index) {
                              final tech = _pendingTechnicians[index];
                              final shopName = (tech['shop_name'] as String?) ??
                                  (tech['full_name'] as String?) ??
                                  'Teknisi';
                              final services =
                                  TechnicianProfile.deserializeServices(
                                      tech['services']);
                              final price = tech['price_estimate'] as int?;

                              return OutlinedSurface(
                                margin: const EdgeInsets.only(bottom: 12),
                                padding:
                                    const EdgeInsets.all(AppSpacing.medium),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        const CircleAvatar(
                                          backgroundColor: AppColors.greenLight,
                                          child: Icon(Icons.store,
                                              color: AppColors.greenDark),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                shopName,
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .titleMedium,
                                              ),
                                              Text(
                                                'Pemilik: ${tech['full_name'] ?? '-'} · ${tech['email'] ?? ''}',
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .bodySmall,
                                              ),
                                            ],
                                          ),
                                        ),
                                        const StatusPill(
                                          label: 'Pending',
                                          color: AppColors.statusOrange,
                                          icon: Icons.hourglass_top,
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    if (tech['address'] != null)
                                      _infoTile(Icons.location_on_outlined,
                                          'Alamat: ${tech['address']}'),
                                    if (tech['phone'] != null)
                                      _infoTile(Icons.phone_outlined,
                                          'HP: ${tech['phone']}'),
                                    if (services.isNotEmpty)
                                      _infoTile(
                                        Icons.build_outlined,
                                        'Layanan: ${services.map((s) => ServiceType.fromDbValue(s).label).join(', ')}',
                                      ),
                                    if (price != null)
                                      _infoTile(
                                        Icons.payments_outlined,
                                        'Harga dasar: ${Formatters.rupiah(price)}',
                                      ),
                                    const SizedBox(height: 12),
                                    Text(
                                      'Dokumen (ketuk untuk pratinjau):',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall,
                                    ),
                                    const SizedBox(height: 8),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: [
                                        _docChip(
                                            'KTP', tech['ktp_url'] as String?),
                                        _docChip(
                                            'SIM', tech['sim_url'] as String?),
                                        _docChip('STNK',
                                            tech['stnk_url'] as String?),
                                        _docChip('Foto Toko',
                                            tech['shop_photo_url'] as String?),
                                      ],
                                    ),
                                    const SizedBox(height: 16),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: OutlinedButton.icon(
                                            onPressed: () => _confirmAndReject(
                                              tech['id'] as String,
                                              shopName,
                                            ),
                                            icon: const Icon(Icons.close),
                                            label: const Text('Tolak'),
                                            style: OutlinedButton.styleFrom(
                                              foregroundColor: AppColors.error,
                                              side: const BorderSide(
                                                  color: AppColors.error),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: ElevatedButton.icon(
                                            onPressed: () => _approve(
                                              tech['id'] as String,
                                              shopName,
                                            ),
                                            icon: const Icon(Icons.check),
                                            label: const Text('Setujui'),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ),
    );
  }

  Widget _infoTile(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Icon(icon, size: 15, color: AppColors.inkMuted),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: Theme.of(context).textTheme.bodySmall),
          ),
        ],
      ),
    );
  }

  Widget _docChip(String label, String? url) {
    final hasUrl = url != null && url.isNotEmpty;
    return ActionChip(
      avatar: Icon(
        hasUrl ? Icons.visibility_outlined : Icons.cancel_outlined,
        size: 16,
        color: hasUrl ? AppColors.green : AppColors.inkMuted,
      ),
      label: Text(
        hasUrl ? label : '$label (kosong)',
        style: TextStyle(
          fontSize: 12,
          color: hasUrl ? AppColors.ink : AppColors.inkMuted,
        ),
      ),
      backgroundColor: hasUrl ? AppColors.greenLight : AppColors.surface,
      side: BorderSide(
        color: hasUrl
            ? AppColors.green.withValues(alpha: 0.35)
            : AppColors.outlineVariant,
      ),
      onPressed: hasUrl ? () => _previewDocument(label, url) : null,
    );
  }
}
