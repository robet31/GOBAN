import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart' hide Haversine;
import 'package:url_launcher/url_launcher.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/constants/enums.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/haversine.dart';
import '../../../core/widgets/bango_mascot.dart';
import '../../../core/widgets/error_screen.dart';
import '../../../core/widgets/outlined_surface.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../models/order_model.dart';
import '../../auth/bloc/auth_bloc.dart';
import '../../auth/bloc/auth_state.dart';
import '../bloc/order_bloc.dart';
import '../bloc/order_event.dart';

/// Order tracking screen showing status timeline, customer pin, and actions.
class OrderTrackingScreen extends StatefulWidget {
  final String orderId;

  const OrderTrackingScreen({
    super.key,
    required this.orderId,
  });

  @override
  State<OrderTrackingScreen> createState() => _OrderTrackingScreenState();
}

class _OrderTrackingScreenState extends State<OrderTrackingScreen> {
  final MapController _mapController = MapController();
  OrderModel? _lastOrder;

  @override
  void initState() {
    super.initState();
    _loadDetail();
  }

  void _loadDetail() {
    context.read<OrderBloc>().add(OrderLoadDetail(widget.orderId));
  }

  Future<void> _openChat(OrderModel order, String userId) async {
    await context.push(Routes.chatPath(order.id), extra: userId);
    if (mounted) _loadDetail();
  }

  Future<void> _openPayment(OrderModel order) async {
    await context.push(Routes.paymentPath(order.id));
    if (mounted) _loadDetail();
  }

  Future<void> _callPhone(String? phone) async {
    if (phone == null || phone.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nomor telepon belum tersedia.')),
      );
      return;
    }
    final uri = Uri(scheme: 'tel', path: phone.trim());
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Hubungi di: ${Formatters.phoneNumber(phone)}')),
      );
    }
  }

  void _handleFallbackBack() {
    final authState = context.read<AuthBloc>().state;
    final isTechnician = authState is AuthAuthenticated &&
        authState.user.role == UserRole.technician;
    context.go(isTechnician ? Routes.technicianDashboard : Routes.orders);
  }

  @override
  Widget build(BuildContext context) {
    final canPop = context.canPop();
    return PopScope(
      canPop: canPop,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _handleFallbackBack();
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.canvas,
        appBar: AppBar(
          leading: canPop
              ? null
              : IconButton(
                  tooltip: 'Kembali',
                  icon: const Icon(Icons.arrow_back),
                  onPressed: _handleFallbackBack,
                ),
          title: const Text('Detail Pesanan'),
          actions: [
            IconButton(
              tooltip: 'Muat ulang',
              icon: const Icon(Icons.refresh),
              onPressed: _loadDetail,
            ),
          ],
        ),
        body: BlocConsumer<OrderBloc, OrderState>(
          listener: (context, state) {
            if (state is OrderDetailLoaded) {
              _lastOrder = state.order;
            } else if (state is OrderError) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(state.message),
                  backgroundColor: AppColors.error,
                ),
              );
            }
          },
          builder: (context, state) {
            if (state is OrderLoading && _lastOrder == null) {
              return const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 12),
                    Text('Memuat status order...'),
                  ],
                ),
              );
            }
            if (state is OrderError && _lastOrder == null) {
              return ErrorScreen(
                message: state.message,
                onRetry: _loadDetail,
              );
            }
            final order = state is OrderDetailLoaded ? state.order : _lastOrder;
            if (order == null) return const SizedBox.shrink();
            return _buildContent(order);
          },
        ),
      ),
    );
  }

  Widget _buildContent(OrderModel order) {
    final customerPos = LatLng(order.customerLat, order.customerLng);
    final authState = context.read<AuthBloc>().state;
    final currentUser = authState is AuthAuthenticated ? authState.user : null;

    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: RefreshIndicator(
            onRefresh: () async => _loadDetail(),
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.medium),
              children: [
                _buildStatusBanner(order),
                const SizedBox(height: AppSpacing.medium),
                if (order.technicianName != null ||
                    order.customerName != null) ...[
                  _buildParticipantCard(
                      order, currentUser?.id, currentUser?.role),
                  const SizedBox(height: AppSpacing.medium),
                ],
                OutlinedSurface(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Perjalanan pesanan',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: AppSpacing.medium),
                      OrderStatusTimeline(order: order),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.medium),
                OutlinedSurface(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Lokasi pelanggan',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: AppSpacing.small),
                      ClipRRect(
                        borderRadius:
                            BorderRadius.circular(AppSpacing.radiusMedium),
                        child: SizedBox(
                          height: 170,
                          child: FlutterMap(
                            mapController: _mapController,
                            options: MapOptions(
                              initialCenter: customerPos,
                              initialZoom: 15,
                            ),
                            children: [
                              TileLayer(
                                urlTemplate: ApiConstants.osmTileUrl,
                                userAgentPackageName: ApiConstants.userAgent,
                              ),
                              MarkerLayer(
                                markers: [
                                  Marker(
                                    point: customerPos,
                                    width: 40,
                                    height: 40,
                                    child: const Icon(
                                      Icons.location_pin,
                                      color: AppColors.green,
                                      size: 40,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.small),
                      if (order.customerAddress != null) ...[
                        Text(
                          order.customerAddress!,
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: AppColors.ink,
                                  ),
                        ),
                        const SizedBox(height: 6),
                      ],
                      const OutlinedSurface(
                        color: AppColors.accentOrangeLight,
                        borderSide: BorderSide.none,
                        padding: EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.location_disabled_outlined,
                              size: 16,
                              color: AppColors.accentOrange,
                            ),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Lokasi teknisi belum dibagikan live.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.ink,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.medium),
                OutlinedSurface(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Rincian order & pembayaran',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: AppSpacing.small),
                      _detailRow(context, 'Layanan', order.serviceLabel),
                      _detailRow(
                        context,
                        'Biaya',
                        order.price != null && order.price! > 0
                            ? Formatters.rupiah(order.price!)
                            : 'Ditentukan teknisi',
                      ),
                      if (order.distanceKm != null) ...[
                        _detailRow(
                          context,
                          'Jarak estimasi',
                          Formatters.distanceKm(order.distanceKm!),
                        ),
                        _detailRow(
                          context,
                          'Perkiraan waktu',
                          Formatters.etaMinutes(
                            Haversine.estimateMinutesFromDistance(
                                order.distanceKm!),
                          ),
                        ),
                      ],
                      if (order.paymentMethod != null)
                        _detailRow(
                          context,
                          'Metode bayar',
                          order.paymentMethod!.label,
                        ),
                      if (order.description != null &&
                          order.description!.isNotEmpty)
                        _detailRow(context, 'Catatan', order.description!),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.medium),
                _buildActionPanel(order),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatusBanner(OrderModel order) {
    final pose = switch (order.status) {
      OrderStatus.waiting => BanGoPose.thinking,
      OrderStatus.accepted => BanGoPose.ridingScooter,
      OrderStatus.ongoing => BanGoPose.withWrench,
      OrderStatus.completed => BanGoPose.celebrating,
      OrderStatus.cancelled => BanGoPose.apologizing,
    };

    return OutlinedSurface(
      child: Row(
        children: [
          BanGoMascot(pose: pose, width: 68),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                StatusBadge(status: order.status),
                const SizedBox(height: 6),
                Text(
                  _statusMessage(order),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 2),
                Text(
                  'Order #${order.id.substring(0, 8).toUpperCase()}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildParticipantCard(
    OrderModel order,
    String? currentUserId,
    UserRole? currentRole,
  ) {
    final isTechView = currentRole == UserRole.technician;
    final title = isTechView
        ? (order.customerName ?? 'Pelanggan')
        : (order.technicianName ?? 'Menunggu teknisi');
    final canChat = currentUserId != null &&
        (currentUserId == order.customerId ||
            currentUserId == order.technicianId) &&
        order.technicianId != null;

    return OutlinedSurface(
      child: Row(
        children: [
          CircleAvatar(
            radius: 24,
            backgroundColor: AppColors.greenLight,
            child: !isTechView && order.technicianAvatar != null
                ? ClipOval(
                    child: Image.network(
                      order.technicianAvatar!,
                      fit: BoxFit.cover,
                      width: 48,
                      height: 48,
                      errorBuilder: (_, __, ___) => Text(
                        title[0].toUpperCase(),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: AppColors.greenDark,
                        ),
                      ),
                    ),
                  )
                : Text(
                    title[0].toUpperCase(),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppColors.greenDark,
                    ),
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleMedium),
                if (!isTechView && order.technicianRating != null)
                  Row(
                    children: [
                      const Icon(Icons.star,
                          size: 14, color: AppColors.statusOrange),
                      const SizedBox(width: 4),
                      Text(
                        order.technicianRating!.toStringAsFixed(1),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  )
                else
                  Text(
                    isTechView ? 'Pelanggan GO-BAN' : 'Teknisi mitra',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
              ],
            ),
          ),
          if (!isTechView && order.technicianPhone != null) ...[
            IconButton(
              tooltip: 'Hubungi telepon',
              onPressed: () => _callPhone(order.technicianPhone),
              icon: const Icon(Icons.phone_outlined, color: AppColors.green),
              style: IconButton.styleFrom(
                backgroundColor: AppColors.greenLight,
              ),
            ),
            const SizedBox(width: 6),
          ],
          if (canChat)
            IconButton(
              tooltip: 'Buka chat',
              onPressed: () => _openChat(order, currentUserId),
              icon:
                  const Icon(Icons.chat_bubble_outline, color: AppColors.green),
              style: IconButton.styleFrom(
                backgroundColor: AppColors.greenLight,
              ),
            ),
        ],
      ),
    );
  }

  Widget _detailRow(BuildContext context, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: AppColors.inkMuted,
                ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              style: Theme.of(context).textTheme.titleSmall,
              textAlign: TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionPanel(OrderModel order) {
    final authState = context.read<AuthBloc>().state;
    if (authState is! AuthAuthenticated) return const SizedBox.shrink();
    final user = authState.user;
    final isCustomer = user.id == order.customerId;
    final isAssignedTechnician = user.id == order.technicianId;
    final canTechnicianRespond = user.role == UserRole.technician &&
        order.status == OrderStatus.waiting &&
        (order.technicianId == null || order.technicianId == user.id);
    final canChat = (isCustomer || isAssignedTechnician) &&
        order.technicianId != null &&
        order.isActive;

    final buttons = <Widget>[];

    if (canTechnicianRespond) {
      buttons.add(
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => context.read<OrderBloc>().add(
                      OrderReject(orderId: order.id, technicianId: user.id),
                    ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.error,
                  side: const BorderSide(color: AppColors.error),
                ),
                child: const Text('Tolak'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: ElevatedButton(
                onPressed: () => context.read<OrderBloc>().add(
                      OrderAccept(orderId: order.id, technicianId: user.id),
                    ),
                child: const Text('Terima'),
              ),
            ),
          ],
        ),
      );
    }

    if (isAssignedTechnician && order.status == OrderStatus.accepted) {
      buttons.add(
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: () => context.read<OrderBloc>().add(OrderStartService(
                  orderId: order.id,
                  technicianId: user.id,
                )),
            icon: const Icon(Icons.handyman_outlined),
            label: const Text('Mulai servis'),
          ),
        ),
      );
    }

    if (isAssignedTechnician && order.status == OrderStatus.ongoing) {
      buttons.add(
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: () => _showCompletionPriceDialog(order, user.id),
            icon: const Icon(Icons.task_alt_outlined),
            label: const Text('Selesaikan servis'),
          ),
        ),
      );
    }

    if (isCustomer && order.status == OrderStatus.completed) {
      buttons.add(
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: () => _openPayment(order),
            icon: const Icon(Icons.receipt_long_outlined),
            label: const Text('Lanjut ke pembayaran & ulasan'),
          ),
        ),
      );
    }

    if (canChat) {
      if (buttons.isNotEmpty) buttons.add(const SizedBox(height: 10));
      buttons.add(
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: () => _openChat(order, user.id),
            icon: const Icon(Icons.chat_bubble_outline),
            label: const Text('Buka chat'),
          ),
        ),
      );
    }

    if (isCustomer && order.status == OrderStatus.waiting) {
      if (buttons.isNotEmpty) buttons.add(const SizedBox(height: 10));
      buttons.add(
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: () => _confirmCancellation(order, user.id),
            icon: const Icon(Icons.cancel_outlined),
            label: const Text('Batalkan order'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.error,
              side: const BorderSide(color: AppColors.error),
            ),
          ),
        ),
      );
    }

    if (buttons.isEmpty) return const SizedBox.shrink();
    return Column(children: buttons);
  }

  Future<void> _confirmCancellation(OrderModel order, String customerId) async {
    final cancelled = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Batalkan order?'),
            content: const Text(
              'Teknisi tidak akan lagi menerima permintaan ini.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Kembali'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.error,
                ),
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Batalkan order'),
              ),
            ],
          ),
        ) ??
        false;
    if (cancelled && mounted) {
      context.read<OrderBloc>().add(OrderCancel(
            orderId: order.id,
            customerId: customerId,
          ));
    }
  }

  Future<void> _showCompletionPriceDialog(
    OrderModel order,
    String technicianId,
  ) async {
    final price = await showDialog<int>(
      context: context,
      builder: (_) =>
          _CompletionPriceDialog(initialPrice: order.price ?? 15000),
    );
    if (price != null && price >= 0 && mounted) {
      context.read<OrderBloc>().add(OrderComplete(
            orderId: order.id,
            technicianId: technicianId,
            finalPrice: price,
          ));
    }
  }

  String _statusMessage(OrderModel order) {
    switch (order.status) {
      case OrderStatus.waiting:
        return 'Mencari teknisi terdekat...';
      case OrderStatus.accepted:
        return 'Teknisi sedang menuju lokasi Anda';
      case OrderStatus.ongoing:
        return 'Servis sedang dikerjakan';
      case OrderStatus.completed:
        return 'Servis selesai!';
      case OrderStatus.cancelled:
        return 'Order dibatalkan';
    }
  }
}

class _CompletionPriceDialog extends StatefulWidget {
  final int initialPrice;

  const _CompletionPriceDialog({required this.initialPrice});

  @override
  State<_CompletionPriceDialog> createState() => _CompletionPriceDialogState();
}

class _CompletionPriceDialogState extends State<_CompletionPriceDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: '${widget.initialPrice}');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Selesaikan servis'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        keyboardType: TextInputType.number,
        decoration: const InputDecoration(
          labelText: 'Harga akhir (Rp)',
          hintText: 'Contoh: 25000',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(
            context,
            int.tryParse(_controller.text.trim()),
          ),
          child: const Text('Selesaikan'),
        ),
      ],
    );
  }
}

/// Visual order timeline keeping semantic labels and timestamps.
class OrderStatusTimeline extends StatelessWidget {
  final OrderModel order;

  const OrderStatusTimeline({super.key, required this.order});

  @override
  Widget build(BuildContext context) {
    if (order.status == OrderStatus.cancelled) {
      return Semantics(
        label: 'Status order ${order.status.label}',
        child: Row(
          children: [
            const Icon(Icons.cancel, color: AppColors.error, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                '${OrderStatus.cancelled.label} · ${Formatters.dateTimeIndonesian(order.createdAt)}',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: AppColors.error,
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ),
          ],
        ),
      );
    }

    final steps = [
      OrderStatus.waiting,
      OrderStatus.accepted,
      OrderStatus.ongoing,
      OrderStatus.completed,
    ];
    final currentIndex = steps.indexOf(order.status);

    return Semantics(
      label: 'Status order ${order.status.label}',
      child: Column(
        children: steps.map((status) {
          final index = steps.indexOf(status);
          final reached = currentIndex >= index;
          final isLast = index == steps.length - 1;
          final timestamp = status == OrderStatus.accepted
              ? order.acceptedAt
              : status == OrderStatus.completed
                  ? order.completedAt
                  : index == 0
                      ? order.createdAt
                      : null;

          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 24,
                child: Column(
                  children: [
                    Icon(
                      reached
                          ? Icons.check_circle
                          : Icons.radio_button_unchecked,
                      color: reached ? AppColors.green : AppColors.outline,
                      size: 20,
                    ),
                    if (!isLast)
                      Container(
                        width: 2,
                        height: 22,
                        color: reached
                            ? AppColors.greenLight
                            : AppColors.outlineVariant,
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Text(
                    timestamp == null
                        ? status.label
                        : '${status.label} · ${Formatters.dateTimeIndonesian(timestamp)}',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight:
                              reached ? FontWeight.w600 : FontWeight.w400,
                          color: reached ? AppColors.ink : AppColors.inkMuted,
                        ),
                  ),
                ),
              ),
            ],
          );
        }).toList(),
      ),
    );
  }
}
