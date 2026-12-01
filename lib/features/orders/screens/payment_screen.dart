import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/constants/enums.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/bango_mascot.dart';
import '../../../core/widgets/outlined_surface.dart';
import '../../../core/widgets/state_panel.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../models/order_model.dart';
import '../../../services/payment_service.dart';
import '../../auth/bloc/auth_bloc.dart';
import '../../auth/bloc/auth_state.dart';
import '../bloc/order_bloc.dart';
import '../bloc/order_event.dart';
import '../widgets/review_form.dart';

/// Payment confirmation and review screen.
class PaymentScreen extends StatefulWidget {
  final String orderId;

  const PaymentScreen({super.key, required this.orderId});

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  bool _isConfirmed = false;
  bool _isSubmitting = false;
  bool _isPaying = false;
  String? _checkoutUrl;

  @override
  void initState() {
    super.initState();
    context.read<OrderBloc>().add(OrderLoadDetail(widget.orderId));
  }

  Future<void> _processIpaymuPayment(OrderModel order) async {
    setState(() => _isPaying = true);

    try {
      final authState = context.read<AuthBloc>().state;
      String customerName = 'Customer GOBAN';
      String customerEmail = 'customer@goban.my.id';
      String customerPhone = '08123456789';

      if (authState is AuthAuthenticated) {
        customerName = authState.user.fullName;
        customerEmail = authState.user.email;
        customerPhone = authState.user.phone ?? '08123456789';
      }

      final url = await PaymentService.instance.createCheckoutSession(
        orderId: order.id,
        amount:
            (order.price != null && order.price! > 0) ? order.price! : 15000,
        customerName: customerName,
        customerPhone: customerPhone,
        customerEmail: customerEmail,
      );

      final uri = Uri.parse(url);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
        if (mounted) {
          setState(() {
            _checkoutUrl = url;
            _isPaying = false;
          });
        }
      } else {
        throw const PaymentException('Link pembayaran tidak dapat dibuka.');
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isPaying = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Pembayaran belum dapat dibuat. Silakan coba lagi.'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(title: const Text('Pembayaran')),
      body: BlocConsumer<OrderBloc, OrderState>(
        listener: (context, state) {
          if (state is OrderReviewSubmitted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Ulasan berhasil dikirim!'),
                backgroundColor: AppColors.success,
              ),
            );
            context.pop();
          } else if (state is OrderError && _isSubmitting) {
            setState(() => _isSubmitting = false);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.message),
                backgroundColor: AppColors.error,
              ),
            );
          }
        },
        builder: (context, state) {
          if (state is OrderLoading) {
            return const Center(child: CircularProgressIndicator());
          }
          if (state is OrderDetailLoaded) {
            return _buildContent(state.order);
          }
          if (state is OrderError) {
            return StatePanel(
              title: 'Pembayaran tidak dapat dimuat',
              message: state.message,
              icon: Icons.receipt_long_outlined,
              tone: StatePanelTone.error,
            );
          }
          return const SizedBox.shrink();
        },
      ),
    );
  }

  Widget _buildContent(OrderModel order) {
    final isTransfer = order.paymentMethod == PaymentMethod.transfer;

    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.medium),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                OutlinedSurface(
                  padding: const EdgeInsets.all(AppSpacing.large),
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
                                  'Total Pembayaran',
                                  style: Theme.of(context).textTheme.labelLarge,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  order.price != null && order.price! > 0
                                      ? Formatters.rupiah(order.price!)
                                      : 'Ditentukan teknisi',
                                  style: Theme.of(context)
                                      .textTheme
                                      .displaySmall
                                      ?.copyWith(color: AppColors.green),
                                ),
                              ],
                            ),
                          ),
                          StatusPill(
                            label: _isConfirmed
                                ? (isTransfer
                                    ? 'Menunggu verifikasi'
                                    : 'Terkonfirmasi')
                                : 'Menunggu konfirmasi',
                            color: _isConfirmed && !isTransfer
                                ? AppColors.green
                                : AppColors.statusOrange,
                            icon: _isConfirmed && !isTransfer
                                ? Icons.check_circle_outline
                                : Icons.hourglass_top,
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.small),
                      Text(
                        'Metode: ${order.paymentMethod?.label ?? 'Tunai'}',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: AppColors.inkMuted,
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
                      Text('Rincian',
                          style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 12),
                      _detailRow('Layanan', order.serviceLabel),
                      if (order.technicianName != null)
                        _detailRow('Teknisi', order.technicianName!),
                      if (order.distanceKm != null)
                        _detailRow(
                            'Jarak', Formatters.distanceKm(order.distanceKm!)),
                      _detailRow('Waktu',
                          Formatters.dateTimeIndonesian(order.createdAt)),
                      const Divider(height: 22),
                      _detailRow(
                        'Total',
                        order.price != null && order.price! > 0
                            ? Formatters.rupiah(order.price!)
                            : '-',
                        isBold: true,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.medium),
                if (isTransfer)
                  OutlinedSurface(
                    color: AppColors.statusOrangeLight,
                    borderSide: BorderSide.none,
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.info_outline,
                          size: 18,
                          color: AppColors.statusOrange,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Transfer iPaymu pada versi ini belum terhubung ke webhook verifikasi otomatis. Status tetap menunggu konfirmasi sampai diperiksa.',
                            style:
                                Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: AppColors.ink,
                                    ),
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: AppSpacing.medium),
                if (!_isConfirmed) ...[
                  if (isTransfer) ...[
                    if (_checkoutUrl == null)
                      ElevatedButton.icon(
                        onPressed: _isPaying
                            ? null
                            : () => _processIpaymuPayment(order),
                        icon: _isPaying
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.payment),
                        label: Text(
                          _isPaying
                              ? 'Membuat Tagihan...'
                              : 'Bayar Sekarang (iPaymu)',
                        ),
                      )
                    else
                      OutlinedSurface(
                        child: Column(
                          children: [
                            const BanGoMascot(
                              pose: BanGoPose.thinking,
                              width: 110,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Menunggu Pembayaran iPaymu',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Halaman pembayaran telah dibuka di peramban Anda.',
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: () async {
                                      final uri = Uri.parse(_checkoutUrl!);
                                      if (await canLaunchUrl(uri)) {
                                        await launchUrl(uri,
                                            mode:
                                                LaunchMode.externalApplication);
                                      }
                                    },
                                    child: const Text('Buka Ulang'),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: ElevatedButton(
                                    onPressed: () =>
                                        setState(() => _isConfirmed = true),
                                    child: const Text('Saya Sudah Bayar'),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                  ] else
                    ElevatedButton(
                      onPressed: () => setState(() => _isConfirmed = true),
                      child: const Text('Konfirmasi Pembayaran Tunai'),
                    ),
                ] else ...[
                  OutlinedSurface(
                    color: AppColors.greenLight,
                    borderSide: BorderSide.none,
                    child: Row(
                      children: [
                        const BanGoMascot(
                          pose: BanGoPose.thumbsUp,
                          width: 56,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            isTransfer
                                ? 'Konfirmasi manual dicatat. Silakan beri ulasan layanan.'
                                : 'Pembayaran tunai dikonfirmasi! Silakan beri ulasan.',
                            style: Theme.of(context)
                                .textTheme
                                .titleSmall
                                ?.copyWith(color: AppColors.greenDark),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.medium),
                  ReviewForm(
                    isLoading: _isSubmitting,
                    onSubmit: (rating, comment) {
                      final authState = context.read<AuthBloc>().state;
                      if (authState is! AuthAuthenticated) return;
                      setState(() => _isSubmitting = true);
                      context.read<OrderBloc>().add(OrderSubmitReview(
                            orderId: order.id,
                            reviewerId: authState.user.id,
                            rating: rating,
                            comment: comment,
                          ));
                    },
                  ),
                ],
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _detailRow(String label, String value, {bool isBold = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: isBold
                ? Theme.of(context).textTheme.titleMedium
                : Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: AppColors.inkMuted,
                    ),
          ),
          Text(
            value,
            style: isBold
                ? Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(color: AppColors.green)
                : Theme.of(context).textTheme.titleSmall,
          ),
        ],
      ),
    );
  }
}
