import 'package:flutter/material.dart';

import '../../../core/constants/enums.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/bango_mascot.dart';
import '../../../core/widgets/error_screen.dart';
import '../../../core/widgets/outlined_surface.dart';
import '../../../core/widgets/state_panel.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../services/database_service.dart';
import '../../../services/notification_service.dart';
import '../widgets/admin_shell.dart';

/// Admin screen to moderate UGC locations.
class ModerateLocationsScreen extends StatefulWidget {
  const ModerateLocationsScreen({super.key});

  @override
  State<ModerateLocationsScreen> createState() =>
      _ModerateLocationsScreenState();
}

class _ModerateLocationsScreenState extends State<ModerateLocationsScreen> {
  List<Map<String, dynamic>> _pendingLocations = [];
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
        '''SELECT l.*, u.full_name as added_by_name
           FROM locations l
           JOIN users u ON l.added_by = u.id
           WHERE l.status = 'pending'
           ORDER BY l.created_at DESC''',
      );
      if (mounted) setState(() => _pendingLocations = results);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Antrean moderasi lokasi tidak dapat dimuat.');
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _approve(int locationId, String addedBy, String name) async {
    await DatabaseService.instance.execute(
      "UPDATE locations SET status = 'approved' WHERE id = ?",
      [locationId],
    );
    await DatabaseService.instance.sync();
    await NotificationService().notifyLocationApproved(
      userId: addedBy,
      locationName: name,
    );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$name disetujui dan tampil di peta publik.'),
          backgroundColor: AppColors.success,
        ),
      );
    }
    _loadPending();
  }

  Future<void> _confirmAndReject(int locationId, String name) async {
    final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Tolak titik lokasi?'),
            content: Text(
              'Titik "$name" akan ditandai rejected dan tidak ditampilkan pada peta.',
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
                child: const Text('Tolak'),
              ),
            ],
          ),
        ) ??
        false;
    if (!confirmed) return;

    await DatabaseService.instance.execute(
      "UPDATE locations SET status = 'rejected' WHERE id = ?",
      [locationId],
    );
    await DatabaseService.instance.sync();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Titik $name ditolak.')),
      );
    }
    _loadPending();
  }

  @override
  Widget build(BuildContext context) {
    return AdminShell(
      title: 'Moderasi Lokasi',
      currentRoute: Routes.adminModerateLocations,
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
              : _pendingLocations.isEmpty
                  ? const StatePanel(
                      title: 'Antrean lokasi kosong',
                      message: 'Tidak ada titik baru yang perlu dimoderasi.',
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
                            itemCount: _pendingLocations.length,
                            itemBuilder: (context, index) {
                              final loc = _pendingLocations[index];
                              final name =
                                  (loc['name'] as String?) ?? 'Lokasi baru';
                              final lat = (loc['lat'] as num?)?.toDouble();
                              final lng = (loc['lng'] as num?)?.toDouble();

                              return OutlinedSurface(
                                margin: const EdgeInsets.only(bottom: 12),
                                padding:
                                    const EdgeInsets.all(AppSpacing.medium),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (loc['photo_url'] != null) ...[
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(12),
                                        child: Image.network(
                                          loc['photo_url'] as String,
                                          height: 150,
                                          width: double.infinity,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, __, ___) =>
                                              const SizedBox.shrink(),
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                    ],
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            name,
                                            style: Theme.of(context)
                                                .textTheme
                                                .titleMedium,
                                          ),
                                        ),
                                        const StatusPill(
                                          label: 'Pending',
                                          color: AppColors.statusOrange,
                                          icon: Icons.hourglass_top,
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    StatusPill(
                                      label: LocationCategory.fromDbValue(
                                        loc['category'] as String? ?? '',
                                      ).label,
                                      color: AppColors.accentOrange,
                                      icon: Icons.category_outlined,
                                    ),
                                    const SizedBox(height: 8),
                                    if (loc['address'] != null)
                                      _meta(Icons.location_on_outlined,
                                          loc['address'] as String),
                                    if (loc['phone'] != null)
                                      _meta(Icons.phone_outlined,
                                          loc['phone'] as String),
                                    if (lat != null && lng != null)
                                      _meta(
                                        Icons.pin_drop_outlined,
                                        'Koordinat: ${lat.toStringAsFixed(5)}, ${lng.toStringAsFixed(5)}',
                                      ),
                                    _meta(
                                      Icons.person_outline,
                                      'Ditambahkan oleh: ${loc['added_by_name'] ?? 'Unknown'}',
                                    ),
                                    const SizedBox(height: 14),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: OutlinedButton(
                                            onPressed: () => _confirmAndReject(
                                              loc['id'] as int,
                                              name,
                                            ),
                                            style: OutlinedButton.styleFrom(
                                              foregroundColor: AppColors.error,
                                              side: const BorderSide(
                                                color: AppColors.error,
                                              ),
                                            ),
                                            child: const Text('Tolak'),
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: ElevatedButton(
                                            onPressed: () => _approve(
                                              loc['id'] as int,
                                              loc['added_by'] as String,
                                              name,
                                            ),
                                            child: const Text('Setujui'),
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

  Widget _meta(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Icon(icon, size: 15, color: AppColors.inkMuted),
          const SizedBox(width: 6),
          Expanded(
            child: Text(text, style: Theme.of(context).textTheme.bodySmall),
          ),
        ],
      ),
    );
  }
}
