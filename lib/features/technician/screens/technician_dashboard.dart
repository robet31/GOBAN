import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/enums.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/bango_mascot.dart';
import '../../../core/widgets/metric_tile.dart';
import '../../../core/widgets/outlined_surface.dart';
import '../../../core/widgets/state_panel.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../features/auth/bloc/auth_bloc.dart';
import '../../../features/auth/bloc/auth_event.dart';
import '../../../features/auth/bloc/auth_state.dart';
import '../../../models/order_model.dart';
import '../../../models/technician_profile.dart';
import '../../../services/database_service.dart';
import '../../orders/bloc/order_bloc.dart';
import '../../orders/bloc/order_event.dart';
import '../../orders/screens/order_history_screen.dart';
import '../../orders/widgets/order_card.dart';

/// Technician/Mitra operational shell with Beranda, Order, and Profil tabs.
class TechnicianDashboard extends StatefulWidget {
  const TechnicianDashboard({super.key});

  @override
  State<TechnicianDashboard> createState() => _TechnicianDashboardState();
}

class _TechnicianDashboardState extends State<TechnicianDashboard> {
  int _tabIndex = 0;
  bool _isOnline = false;
  int _todayOrders = 0;
  int _todayEarnings = 0;
  double _rating = 0;
  TechnicianProfile? _profile;
  OrderModel? _activeOrder;
  List<OrderModel> _cachedIncoming = const [];

  @override
  void initState() {
    super.initState();
    _loadDashboardData();
    _loadIncoming();
  }

  void _loadIncoming() {
    final authState = context.read<AuthBloc>().state;
    if (authState is AuthAuthenticated) {
      context.read<OrderBloc>().add(OrderLoadIncoming(authState.user.id));
    }
  }

  Future<void> _loadDashboardData() async {
    final authState = context.read<AuthBloc>().state;
    if (authState is! AuthAuthenticated) return;

    final db = DatabaseService.instance;
    try {
      final profiles = await db.query(
        'SELECT * FROM technician_profiles WHERE id = ?',
        [authState.user.id],
      );
      if (profiles.isNotEmpty && mounted) {
        final parsed = TechnicianProfile.fromMap(profiles.first);
        setState(() {
          _profile = parsed;
          _isOnline = parsed.isOnline;
          _rating = parsed.ratingAvg;
        });
      }

      final today = DateTime.now().toIso8601String().substring(0, 10);
      final stats = await db.query(
        "SELECT COUNT(*) as count, COALESCE(SUM(price), 0) as total FROM orders WHERE technician_id = ? AND status = 'completed' AND date(completed_at) = ?",
        [authState.user.id, today],
      );
      if (stats.isNotEmpty && mounted) {
        setState(() {
          _todayOrders = stats.first['count'] as int? ?? 0;
          _todayEarnings = stats.first['total'] as int? ?? 0;
        });
      }

      final activeOrders = await db.query(
        '''SELECT o.*, c.full_name AS customer_name
           FROM orders o
           LEFT JOIN users c ON c.id = o.customer_id
           WHERE o.technician_id = ? AND o.status IN ('accepted', 'ongoing')
           ORDER BY o.accepted_at DESC LIMIT 1''',
        [authState.user.id],
      );
      if (mounted) {
        setState(() {
          _activeOrder = activeOrders.isEmpty
              ? null
              : OrderModel.fromMap(activeOrders.first);
        });
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Data dashboard tidak dapat dimuat.')),
        );
      }
    }
  }

  Future<void> _toggleOnline() async {
    final authState = context.read<AuthBloc>().state;
    if (authState is! AuthAuthenticated) return;

    final newStatus = !_isOnline;
    setState(() => _isOnline = newStatus);
    try {
      await DatabaseService.instance.execute(
        'UPDATE technician_profiles SET is_online = ? WHERE id = ?',
        [newStatus ? 1 : 0, authState.user.id],
      );
      await DatabaseService.instance.sync();
      if (newStatus && mounted) {
        _loadIncoming();
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isOnline = !newStatus);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Status online tidak dapat diperbarui.')),
        );
      }
    }
  }

  Future<void> _openOrderTracking(String orderId) async {
    await context.push(Routes.orderTrackingPath(orderId));
    if (mounted) {
      _loadDashboardData();
      _loadIncoming();
    }
  }

  Future<void> _confirmLogout() async {
    final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Keluar dari akun mitra?'),
            content: const Text(
                'Status online bengkel Anda tetap tersimpan di perangkat.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Batal'),
              ),
              ElevatedButton(
                style:
                    ElevatedButton.styleFrom(backgroundColor: AppColors.error),
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Keluar'),
              ),
            ],
          ),
        ) ??
        false;
    if (confirmed && mounted) {
      context.read<AuthBloc>().add(const AuthLogoutRequested());
      context.go(Routes.login);
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = context.watch<AuthBloc>().state;
    final user = authState is AuthAuthenticated ? authState.user : null;

    const destinations = [
      NavigationDestination(
        icon: Icon(Icons.dashboard_outlined),
        selectedIcon: Icon(Icons.dashboard),
        label: 'Beranda',
      ),
      NavigationDestination(
        icon: Icon(Icons.receipt_long_outlined),
        selectedIcon: Icon(Icons.receipt_long),
        label: 'Order',
      ),
      NavigationDestination(
        icon: Icon(Icons.storefront_outlined),
        selectedIcon: Icon(Icons.storefront),
        label: 'Profil',
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 720;
        final content = _tabIndex == 0
            ? _buildBeranda(user?.fullName ?? 'Mitra')
            : _tabIndex == 1 && user != null
                ? OrderHistoryScreen(userId: user.id, role: UserRole.technician)
                : _buildProfileTab(user?.fullName, user?.email);

        return Scaffold(
          backgroundColor: AppColors.canvas,
          body: isWide
              ? Row(
                  children: [
                    NavigationRail(
                      selectedIndex: _tabIndex,
                      onDestinationSelected: _onTabSelected,
                      labelType: NavigationRailLabelType.all,
                      destinations: destinations
                          .map((d) => NavigationRailDestination(
                                icon: d.icon,
                                selectedIcon: d.selectedIcon,
                                label: Text(d.label),
                              ))
                          .toList(),
                    ),
                    const VerticalDivider(width: 1),
                    Expanded(child: content),
                  ],
                )
              : content,
          bottomNavigationBar: isWide
              ? null
              : DecoratedBox(
                  decoration: const BoxDecoration(
                    color: AppColors.surface,
                    border: Border(
                      top: BorderSide(color: AppColors.outlineVariant),
                    ),
                  ),
                  child: NavigationBar(
                    selectedIndex: _tabIndex,
                    onDestinationSelected: _onTabSelected,
                    destinations: destinations,
                  ),
                ),
        );
      },
    );
  }

  void _onTabSelected(int index) {
    setState(() => _tabIndex = index);
    if (index == 0) {
      _loadDashboardData();
      _loadIncoming();
    }
  }

  Widget _buildBeranda(String fullName) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        title: const Text('Dashboard Teknisi'),
        actions: [
          IconButton(
            tooltip: 'Muat ulang',
            icon: const Icon(Icons.refresh),
            onPressed: () {
              _loadDashboardData();
              _loadIncoming();
            },
          ),
          IconButton(
            tooltip: 'Keluar',
            icon: const Icon(Icons.logout),
            onPressed: _confirmLogout,
          ),
        ],
      ),
      body: BlocListener<OrderBloc, OrderState>(
        listener: (context, state) {
          final authState = context.read<AuthBloc>().state;
          if (state is OrderIncomingLoaded) {
            setState(() => _cachedIncoming = state.orders);
          } else if (state is OrderDetailLoaded &&
              authState is AuthAuthenticated) {
            _loadDashboardData();
            _loadIncoming();
          } else if (state is OrderError) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.message),
                backgroundColor: AppColors.error,
              ),
            );
            _loadIncoming();
          }
        },
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: RefreshIndicator(
              onRefresh: () async {
                await _loadDashboardData();
                _loadIncoming();
              },
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(AppSpacing.medium),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _profile?.shopName ?? 'Halo, $fullName',
                                style:
                                    Theme.of(context).textTheme.headlineMedium,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Kelola ketersediaan & order masuk hari ini.',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        const BanGoMascot(
                          pose: BanGoPose.withWrench,
                          width: 64,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.medium),
                    _buildOnlineToggle(),
                    const SizedBox(height: AppSpacing.medium),
                    _buildStatsRow(),
                    const SizedBox(height: AppSpacing.large),
                    if (_activeOrder != null) ...[
                      Text(
                        'Pekerjaan aktif',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: AppSpacing.small),
                      OrderCard(
                        order: _activeOrder!,
                        onTap: () => _openOrderTracking(_activeOrder!.id),
                      ),
                      const SizedBox(height: AppSpacing.large),
                    ],
                    Text(
                      'Order Masuk',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: AppSpacing.small),
                    BlocBuilder<OrderBloc, OrderState>(
                      builder: (context, state) {
                        final orders = state is OrderIncomingLoaded
                            ? state.orders
                            : _cachedIncoming;

                        if (orders.isEmpty) {
                          return _buildIncomingEmptyState();
                        }

                        return Column(
                          children: [
                            ...orders.map(
                              (order) => OrderCard(
                                order: order,
                                showActions: true,
                                onTap: () => _openOrderTracking(order.id),
                                onAccept: () {
                                  final authState =
                                      context.read<AuthBloc>().state;
                                  if (authState is AuthAuthenticated) {
                                    context.read<OrderBloc>().add(OrderAccept(
                                          orderId: order.id,
                                          technicianId: authState.user.id,
                                        ));
                                  }
                                },
                                onReject: () {
                                  final authState =
                                      context.read<AuthBloc>().state;
                                  if (authState is AuthAuthenticated) {
                                    context.read<OrderBloc>().add(OrderReject(
                                          orderId: order.id,
                                          technicianId: authState.user.id,
                                        ));
                                  }
                                },
                              ),
                            ),
                            const SizedBox(height: 8),
                            OutlinedSurface(
                              color: AppColors.greenLight,
                              borderSide: BorderSide.none,
                              padding: const EdgeInsets.all(12),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.info_outline,
                                    size: 18,
                                    color: AppColors.greenDark,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Menolak order mengembalikan status ke waiting tanpa penunjukan otomatis ke mitra lain.',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                              color: AppColors.greenDark),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildIncomingEmptyState() {
    return StatePanel(
      title: _isOnline ? 'Belum ada order yang cocok' : 'Anda sedang offline',
      message: _isOnline
          ? 'Order baru akan muncul saat pelanggan memilih bengkel Anda.'
          : 'Aktifkan ketersediaan saat siap menerima order lapangan.',
      icon: _isOnline ? Icons.hourglass_empty : Icons.wifi_off,
      tone: StatePanelTone.neutral,
    );
  }

  Widget _buildOnlineToggle() {
    return Semantics(
      label: 'Ketersediaan ${_isOnline ? 'online' : 'offline'}',
      child: OutlinedSurface(
        color: _isOnline ? AppColors.greenLight : AppColors.surface,
        borderSide: BorderSide(
          color: _isOnline ? AppColors.green : AppColors.outlineVariant,
          width: _isOnline ? 1.5 : 1,
        ),
        child: Row(
          children: [
            Icon(
              _isOnline ? Icons.wifi : Icons.wifi_off,
              color: _isOnline ? AppColors.greenDark : AppColors.inkMuted,
            ),
            const SizedBox(width: AppSpacing.medium),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          _isOnline
                              ? 'Bengkel sedang online'
                              : 'Bengkel sedang offline',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      const SizedBox(width: 8),
                      StatusPill(
                        label: _isOnline ? 'ONLINE' : 'OFFLINE',
                        color: _isOnline ? AppColors.green : AppColors.neutral,
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _isOnline
                        ? 'Pelanggan di sekitar dapat melihat dan memesan layanan Anda.'
                        : 'Aktifkan untuk mulai menerima order baru.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            Switch(value: _isOnline, onChanged: (_) => _toggleOnline()),
          ],
        ),
      ),
    );
  }

  Widget _buildStatsRow() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 520 ? 3 : 2;
        final tiles = [
          MetricTile(
            label: 'Order hari ini',
            value: '$_todayOrders',
            icon: Icons.receipt_long,
          ),
          MetricTile(
            label: 'Pendapatan',
            value: Formatters.rupiah(_todayEarnings),
            icon: Icons.payments_outlined,
          ),
          MetricTile(
            label: 'Rating',
            value: _rating.toStringAsFixed(1),
            icon: Icons.star_outline,
            accentColor: AppColors.statusOrange,
          ),
        ];

        return GridView.count(
          crossAxisCount: columns,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: AppSpacing.small,
          crossAxisSpacing: AppSpacing.small,
          childAspectRatio: columns == 3 ? 1.55 : 1.5,
          children: tiles,
        );
      },
    );
  }

  Widget _buildProfileTab(String? fullName, String? email) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(title: const Text('Profil Mitra')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.medium),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                OutlinedSurface(
                  child: Row(
                    children: [
                      const CircleAvatar(
                        radius: 28,
                        backgroundColor: AppColors.greenLight,
                        child: Icon(
                          Icons.store,
                          color: AppColors.greenDark,
                          size: 28,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _profile?.shopName ?? fullName ?? 'Mitra GO-BAN',
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            if (email != null)
                              Text(
                                email,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                          ],
                        ),
                      ),
                      const StatusPill(
                        label: 'Terverifikasi',
                        color: AppColors.green,
                        icon: Icons.verified_rounded,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.medium),
                if (_profile != null)
                  OutlinedSurface(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Detail bengkel',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 10),
                        if (_profile!.address != null)
                          Text('Alamat: ${_profile!.address}'),
                        const SizedBox(height: 6),
                        Text(
                          'Layanan: ${_profile!.services.map((s) => ServiceType.fromDbValue(s).label).join(', ')}',
                        ),
                        const SizedBox(height: 6),
                        if (_profile!.priceEstimate != null)
                          Text(
                            'Harga dasar: ${Formatters.rupiah(_profile!.priceEstimate!)}',
                          ),
                        const SizedBox(height: 6),
                        Text(
                          'Total selesai: ${Formatters.orderCount(_profile!.totalOrders)}',
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: AppSpacing.large),
                OutlinedButton.icon(
                  onPressed: _confirmLogout,
                  icon: const Icon(Icons.logout, color: AppColors.error),
                  label: const Text(
                    'Keluar',
                    style: TextStyle(color: AppColors.error),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: AppColors.error),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
