import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/bango_mascot.dart';
import '../../../core/widgets/metric_tile.dart';
import '../../../core/widgets/outlined_surface.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../services/database_service.dart';
import '../widgets/admin_shell.dart';

/// Operational overview for the two active admin queues.
class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  int _totalUsers = 0;
  int _todayOrders = 0;
  int _pendingTechnicians = 0;
  int _pendingLocations = 0;
  List<Map<String, dynamic>> _techPreview = const [];
  List<Map<String, dynamic>> _locPreview = const [];

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  Future<void> _loadStats() async {
    final db = DatabaseService.instance;
    try {
      final today = DateTime.now().toIso8601String().substring(0, 10);
      final users = await db.query('SELECT COUNT(*) as count FROM users');
      final orders = await db.query(
        'SELECT COUNT(*) as count FROM orders WHERE date(created_at) = ?',
        [today],
      );
      final pendTech = await db.query(
        'SELECT COUNT(*) as count FROM technician_profiles WHERE is_verified = 0',
      );
      final pendLoc = await db.query(
        "SELECT COUNT(*) as count FROM locations WHERE status = 'pending'",
      );
      final techPreview = await db.query(
        '''SELECT tp.id, tp.shop_name, u.full_name
           FROM technician_profiles tp
           JOIN users u ON tp.id = u.id
           WHERE tp.is_verified = 0
           ORDER BY tp.created_at DESC LIMIT 3''',
      );
      final locPreview = await db.query(
        '''SELECT id, name, category
           FROM locations
           WHERE status = 'pending'
           ORDER BY created_at DESC LIMIT 3''',
      );
      if (!mounted) return;
      setState(() {
        _totalUsers = users.first['count'] as int? ?? 0;
        _todayOrders = orders.first['count'] as int? ?? 0;
        _pendingTechnicians = pendTech.first['count'] as int? ?? 0;
        _pendingLocations = pendLoc.first['count'] as int? ?? 0;
        _techPreview = techPreview;
        _locPreview = locPreview;
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Ringkasan operasional tidak dapat dimuat.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AdminShell(
      title: 'Dashboard Admin',
      currentRoute: Routes.adminDashboard,
      actions: [
        IconButton(
          tooltip: 'Muat ulang',
          icon: const Icon(Icons.refresh),
          onPressed: _loadStats,
        ),
      ],
      body: RefreshIndicator(
        onRefresh: _loadStats,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isDesktop = constraints.maxWidth >= 900;
            final isTablet = constraints.maxWidth >= 600;
            return SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(AppSpacing.medium),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1200),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Ringkasan aktivitas lokal',
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Tinjau antrean verifikasi teknisi dan moderasi titik lokasi.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: AppSpacing.medium),
                      GridView.count(
                        crossAxisCount: isDesktop
                            ? 4
                            : isTablet
                                ? 2
                                : 2,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        crossAxisSpacing: AppSpacing.small,
                        mainAxisSpacing: AppSpacing.small,
                        childAspectRatio: isDesktop ? 1.65 : 1.45,
                        children: [
                          MetricTile(
                            label: 'Pengguna',
                            value: '$_totalUsers',
                            icon: Icons.people_outline,
                          ),
                          MetricTile(
                            label: 'Order hari ini',
                            value: '$_todayOrders',
                            icon: Icons.receipt_long,
                          ),
                          MetricTile(
                            label: 'Teknisi pending',
                            value: '$_pendingTechnicians',
                            icon: Icons.verified_user_outlined,
                            accentColor: AppColors.statusOrange,
                          ),
                          MetricTile(
                            label: 'Lokasi pending',
                            value: '$_pendingLocations',
                            icon: Icons.location_on_outlined,
                            accentColor: AppColors.accentOrange,
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.large),
                      if (isDesktop)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: _buildTechQueue()),
                            const SizedBox(width: AppSpacing.medium),
                            Expanded(child: _buildLocationQueue()),
                          ],
                        )
                      else ...[
                        _buildTechQueue(),
                        const SizedBox(height: AppSpacing.medium),
                        _buildLocationQueue(),
                      ],
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildTechQueue() {
    return _QueueCard(
      title: 'Antrean verifikasi teknisi',
      count: _pendingTechnicians,
      emptyText: 'Tidak ada pengajuan teknisi pending.',
      items: _techPreview
          .map(
            (e) => _QueueItem(
              title: (e['shop_name'] as String?) ??
                  (e['full_name'] as String?) ??
                  'Teknisi',
              subtitle: 'Pemilik: ${e['full_name'] ?? '-'}',
            ),
          )
          .toList(),
      onOpenAll: () => context.go(Routes.adminVerifyTechnicians),
    );
  }

  Widget _buildLocationQueue() {
    return _QueueCard(
      title: 'Moderasi lokasi',
      count: _pendingLocations,
      emptyText: 'Tidak ada titik lokasi pending.',
      items: _locPreview
          .map(
            (e) => _QueueItem(
              title: (e['name'] as String?) ?? 'Lokasi baru',
              subtitle: 'Status: menunggu moderasi',
            ),
          )
          .toList(),
      onOpenAll: () => context.go(Routes.adminModerateLocations),
    );
  }
}

class _QueueItem {
  final String title;
  final String subtitle;
  const _QueueItem({required this.title, required this.subtitle});
}

class _QueueCard extends StatelessWidget {
  final String title;
  final int count;
  final String emptyText;
  final List<_QueueItem> items;
  final VoidCallback onOpenAll;

  const _QueueCard({
    required this.title,
    required this.count,
    required this.emptyText,
    required this.items,
    required this.onOpenAll,
  });

  @override
  Widget build(BuildContext context) {
    return OutlinedSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child:
                    Text(title, style: Theme.of(context).textTheme.titleMedium),
              ),
              StatusPill(
                label: '$count menunggu',
                color: count > 0 ? AppColors.statusOrange : AppColors.green,
                icon: count > 0
                    ? Icons.hourglass_top
                    : Icons.check_circle_outline,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.medium),
          if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                children: [
                  const BanGoMascot(pose: BanGoPose.thinking, width: 52),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      emptyText,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            )
          else
            ...items.map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: AppColors.greenLight,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Center(
                        child: Text(
                          'GB',
                          style: TextStyle(
                            color: AppColors.greenDark,
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          Text(
                            item.subtitle,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 6),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: onOpenAll,
              child: const Text('Tinjau antrean'),
            ),
          ),
        ],
      ),
    );
  }
}
