import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/enums.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/bango_mascot.dart';
import '../../../core/widgets/error_screen.dart';
import '../../../core/widgets/shimmer_loading.dart';
import '../../../core/widgets/state_panel.dart';
import '../../../models/order_model.dart';
import '../../ads/ads_config.dart';
import '../../ads/widgets/adaptive_banner.dart';
import '../bloc/order_bloc.dart';
import '../bloc/order_event.dart';
import '../widgets/order_card.dart';

/// Order history list screen with automatic reload on navigation return.
class OrderHistoryScreen extends StatefulWidget {
  final String userId;
  final UserRole role;

  const OrderHistoryScreen({
    super.key,
    required this.userId,
    required this.role,
  });

  @override
  State<OrderHistoryScreen> createState() => _OrderHistoryScreenState();
}

class _OrderHistoryScreenState extends State<OrderHistoryScreen> {
  List<OrderModel>? _cachedOrders;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  void _loadHistory() {
    context.read<OrderBloc>().add(
          OrderLoadHistory(userId: widget.userId, role: widget.role),
        );
  }

  Future<void> _openOrder(OrderModel order) async {
    await context.push(Routes.orderTrackingPath(order.id));
    if (mounted) _loadHistory();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        title: const Text('Pesanan Saya'),
        actions: [
          IconButton(
            tooltip: 'Muat ulang',
            icon: const Icon(Icons.refresh),
            onPressed: _loadHistory,
          ),
        ],
      ),
      body: BlocConsumer<OrderBloc, OrderState>(
        listener: (context, state) {
          if (state is OrderHistoryLoaded) {
            _cachedOrders = state.orders;
          }
        },
        builder: (context, state) {
          if (state is OrderLoading && _cachedOrders == null) {
            return ListView.builder(
              itemCount: 5,
              itemBuilder: (_, __) => const ShimmerCard(),
            );
          }
          if (state is OrderError && _cachedOrders == null) {
            return ErrorScreen(
              message: state.message,
              onRetry: _loadHistory,
            );
          }

          final orders = state is OrderHistoryLoaded
              ? state.orders
              : (_cachedOrders ?? const <OrderModel>[]);

          if (orders.isEmpty) {
            return StatePanel(
              title: 'Belum ada pesanan',
              message: widget.role == UserRole.customer
                  ? 'Pilih teknisi di peta untuk memesan bantuan tambal ban atau servis motor.'
                  : 'Riwayat pekerjaan yang Anda tangani akan tampil di sini.',
              icon: Icons.receipt_long_outlined,
              mascotPose: BanGoPose.thinking,
              action: widget.role == UserRole.customer
                  ? ElevatedButton(
                      onPressed: () => context.go(Routes.home),
                      child: const Text('Cari di Peta'),
                    )
                  : null,
            );
          }

          final showBanner = AdsConfig.isPlacementAllowed(
            AdPlacement.completedOrderHistoryBanner,
            role: widget.role,
            hasCompletedOrder:
                orders.any((o) => o.status == OrderStatus.completed),
          );

          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: RefreshIndicator(
                onRefresh: () async => _loadHistory(),
                child: ListView.builder(
                  padding: const EdgeInsets.only(top: 8, bottom: 24),
                  itemCount: orders.length + (showBanner ? 1 : 0),
                  itemBuilder: (context, index) {
                    if (index == orders.length) {
                      return const AdaptiveBanner(
                        placement: AdPlacement.completedOrderHistoryBanner,
                        role: UserRole.customer,
                        hasCompletedOrder: true,
                      );
                    }
                    final order = orders[index];
                    return OrderCard(
                      order: order,
                      onTap: () => _openOrder(order),
                    );
                  },
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
