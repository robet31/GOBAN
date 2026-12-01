import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/constants/enums.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/outlined_surface.dart';
import '../../../core/widgets/selection_tile.dart';
import '../../../core/widgets/state_panel.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../models/technician_profile.dart';
import '../../../services/geocoding_service.dart';
import '../../../services/location_service.dart';
import '../../auth/bloc/auth_bloc.dart';
import '../../auth/bloc/auth_state.dart';
import '../bloc/order_bloc.dart';
import '../bloc/order_event.dart';
import '../widgets/service_selector.dart';

/// Create order screen with service selection, interactive location picker, and summary.
class CreateOrderScreen extends StatefulWidget {
  final TechnicianProfile? technician;

  const CreateOrderScreen({super.key, this.technician});

  @override
  State<CreateOrderScreen> createState() => _CreateOrderScreenState();
}

class _CreateOrderScreenState extends State<CreateOrderScreen> {
  late ServiceType _selectedService;
  PaymentMethod _paymentMethod = PaymentMethod.cash;
  final _descriptionController = TextEditingController();
  final _manualAddressController = TextEditingController();
  final _manualLatitudeController = TextEditingController();
  final _manualLongitudeController = TextEditingController();
  final MapController _mapController = MapController();

  String? _customerAddress;
  double? _customerLat;
  double? _customerLng;
  bool _isLoading = false;
  bool _isLoadingLocation = false;
  bool _showManualCoords = false;

  @override
  void initState() {
    super.initState();
    _selectedService = _defaultSupportedService();
    _loadLocation();
  }

  ServiceType _defaultSupportedService() {
    final services = widget.technician?.services ?? const <String>[];
    for (final s in services) {
      final parsed = ServiceType.fromDbValue(s);
      if (parsed != ServiceType.other || s == ServiceType.other.dbValue) {
        return parsed;
      }
    }
    return ServiceType.tambalBan;
  }

  Future<void> _loadLocation() async {
    final pos = await LocationService().getCurrentPosition();
    if (pos == null || !mounted) return;
    final address = await GeocodingService().reverseGeocode(
      pos.latitude,
      pos.longitude,
    );
    if (!mounted) return;
    setState(() {
      _customerLat = pos.latitude;
      _customerLng = pos.longitude;
      _customerAddress = address ??
          'GPS: ${pos.latitude.toStringAsFixed(5)}, ${pos.longitude.toStringAsFixed(5)}';
    });
  }

  Future<void> _useDeviceLocation() async {
    setState(() => _isLoadingLocation = true);
    final position =
        await LocationService().getCurrentPosition(requestPermission: true);
    if (position == null) {
      if (mounted) {
        setState(() => _isLoadingLocation = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Lokasi perangkat tidak tersedia. Ketuk peta atau masukkan koordinat manual.',
            ),
          ),
        );
      }
      return;
    }
    final address = await GeocodingService()
        .reverseGeocode(position.latitude, position.longitude);
    if (mounted) {
      setState(() {
        _customerLat = position.latitude;
        _customerLng = position.longitude;
        _customerAddress = address ??
            'GPS: ${position.latitude.toStringAsFixed(5)}, ${position.longitude.toStringAsFixed(5)}';
        _isLoadingLocation = false;
      });
      _mapController.move(position, 15.5);
    }
  }

  void _pickOnMap(LatLng point) {
    setState(() {
      _customerLat = point.latitude;
      _customerLng = point.longitude;
      if (_manualAddressController.text.trim().isNotEmpty) {
        _customerAddress = _manualAddressController.text.trim();
      } else {
        _customerAddress =
            'Pin peta: ${point.latitude.toStringAsFixed(5)}, ${point.longitude.toStringAsFixed(5)}';
      }
    });
  }

  void _setManualCoordinates() {
    final latitude = double.tryParse(_manualLatitudeController.text.trim());
    final longitude = double.tryParse(_manualLongitudeController.text.trim());
    if (latitude == null ||
        longitude == null ||
        latitude < -90 ||
        latitude > 90 ||
        longitude < -180 ||
        longitude > 180) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Masukkan lintang -90..90 dan bujur -180..180.'),
        ),
      );
      return;
    }
    setState(() {
      _customerLat = latitude;
      _customerLng = longitude;
      _customerAddress = _manualAddressController.text.trim().isEmpty
          ? 'Koordinat manual: $latitude, $longitude'
          : _manualAddressController.text.trim();
    });
    _mapController.move(LatLng(latitude, longitude), 15.5);
  }

  void _createOrder() {
    if (widget.technician == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pilih teknisi dari peta terlebih dahulu.'),
        ),
      );
      return;
    }
    if (_customerLat == null || _customerLng == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Pilih lokasi Anda (ketuk peta, GPS, atau koordinat manual) sebelum memesan.',
          ),
        ),
      );
      return;
    }

    final authState = context.read<AuthBloc>().state;
    if (authState is! AuthAuthenticated) return;

    setState(() => _isLoading = true);

    final finalAddress = _manualAddressController.text.trim().isNotEmpty
        ? _manualAddressController.text.trim()
        : _customerAddress;

    context.read<OrderBloc>().add(OrderCreate(
          customerId: authState.user.id,
          technicianId: widget.technician!.id,
          serviceType: _selectedService.dbValue,
          description: _descriptionController.text.trim().isEmpty
              ? null
              : _descriptionController.text.trim(),
          customerLat: _customerLat!,
          customerLng: _customerLng!,
          customerAddress: finalAddress,
          price: _selectedService == ServiceType.other
              ? null
              : _selectedService.defaultPrice,
          paymentMethod: _paymentMethod,
        ));
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    _manualAddressController.dispose();
    _manualLatitudeController.dispose();
    _manualLongitudeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.technician == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Buat Pesanan')),
        body: StatePanel(
          title: 'Teknisi belum dipilih',
          message:
              'Pilih teknisi yang sedang online di peta untuk membuat pesanan baru.',
          icon: Icons.storefront_outlined,
          action: ElevatedButton(
            onPressed: () => context.go(Routes.home),
            child: const Text('Kembali ke Peta'),
          ),
        ),
      );
    }

    final mapCenter = _customerLat != null && _customerLng != null
        ? LatLng(_customerLat!, _customerLng!)
        : LatLng(widget.technician!.lat, widget.technician!.lng);

    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(title: const Text('Buat Pesanan')),
      body: BlocListener<OrderBloc, OrderState>(
        listener: (context, state) {
          if (state is OrderCreated) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Order berhasil dibuat!'),
                backgroundColor: AppColors.success,
              ),
            );
            context.pushReplacement(Routes.orderTrackingPath(state.order.id));
          } else if (state is OrderError) {
            setState(() => _isLoading = false);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.message),
                backgroundColor: AppColors.error,
              ),
            );
          }
        },
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(AppSpacing.medium),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildTechnicianCard(),
                          const SizedBox(height: AppSpacing.large),
                          ServiceSelector(
                            selected: _selectedService,
                            supportedServices: widget.technician!.services,
                            onChanged: (service) =>
                                setState(() => _selectedService = service),
                          ),
                          const SizedBox(height: AppSpacing.medium),
                          TextFormField(
                            controller: _descriptionController,
                            maxLength: 1000,
                            maxLines: 3,
                            decoration: const InputDecoration(
                              labelText: 'Detail Kerusakan (opsional)',
                              hintText:
                                  'Contoh: ban belakang bocor di depan minimarket',
                              prefixIcon: Icon(Icons.description_outlined),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.large),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Lokasi Anda',
                                  style: Theme.of(context).textTheme.titleLarge,
                                ),
                              ),
                              TextButton.icon(
                                onPressed: _isLoadingLocation
                                    ? null
                                    : _useDeviceLocation,
                                icon: _isLoadingLocation
                                    ? const SizedBox(
                                        width: 14,
                                        height: 14,
                                        child: CircularProgressIndicator(
                                            strokeWidth: 2),
                                      )
                                    : const Icon(Icons.my_location, size: 18),
                                label: const Text('Gunakan GPS'),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.small),
                          ClipRRect(
                            borderRadius:
                                BorderRadius.circular(AppSpacing.radiusLarge),
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                border:
                                    Border.all(color: AppColors.outlineVariant),
                                borderRadius: BorderRadius.circular(
                                    AppSpacing.radiusLarge),
                              ),
                              child: SizedBox(
                                height: 180,
                                child: FlutterMap(
                                  mapController: _mapController,
                                  options: MapOptions(
                                    initialCenter: mapCenter,
                                    initialZoom: 15,
                                    onTap: (_, latLng) => _pickOnMap(latLng),
                                  ),
                                  children: [
                                    TileLayer(
                                      urlTemplate: ApiConstants.osmTileUrl,
                                      userAgentPackageName:
                                          ApiConstants.userAgent,
                                    ),
                                    MarkerLayer(
                                      markers: [
                                        if (_customerLat != null &&
                                            _customerLng != null)
                                          Marker(
                                            point: LatLng(
                                                _customerLat!, _customerLng!),
                                            width: 40,
                                            height: 40,
                                            child: const Icon(
                                              Icons.location_pin,
                                              color: AppColors.accentOrange,
                                              size: 38,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          OutlinedSurface(
                            padding: const EdgeInsets.all(12),
                            child: Row(
                              children: [
                                Icon(
                                  _customerLat != null
                                      ? Icons.location_on
                                      : Icons.touch_app_outlined,
                                  color: _customerLat != null
                                      ? AppColors.green
                                      : AppColors.accentOrange,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    _customerAddress ??
                                        'Ketuk peta di atas atau tekan "Gunakan GPS" untuk menandai lokasi Anda.',
                                    style:
                                        Theme.of(context).textTheme.bodySmall,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: AppSpacing.small),
                          TextFormField(
                            controller: _manualAddressController,
                            maxLength: 300,
                            onChanged: (value) {
                              setState(() {
                                if (value.trim().isNotEmpty) {
                                  _customerAddress = value.trim();
                                }
                              });
                            },
                            decoration: const InputDecoration(
                              labelText: 'Patokan / alamat lengkap (opsional)',
                              hintText: 'Contoh: Depan Alfamart Jl. Merdeka 12',
                              prefixIcon:
                                  Icon(Icons.edit_location_alt_outlined),
                              counterText: '',
                            ),
                          ),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton.icon(
                              onPressed: () => setState(
                                  () => _showManualCoords = !_showManualCoords),
                              icon: Icon(_showManualCoords
                                  ? Icons.expand_less
                                  : Icons.pin_drop_outlined),
                              label: Text(_showManualCoords
                                  ? 'Sembunyikan input koordinat'
                                  : 'Masukkan koordinat manual'),
                            ),
                          ),
                          if (_showManualCoords) ...[
                            Row(
                              children: [
                                Expanded(
                                  child: TextFormField(
                                    controller: _manualLatitudeController,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                      decimal: true,
                                      signed: true,
                                    ),
                                    decoration: const InputDecoration(
                                      labelText: 'Lintang',
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: TextFormField(
                                    controller: _manualLongitudeController,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                      decimal: true,
                                      signed: true,
                                    ),
                                    decoration: const InputDecoration(
                                      labelText: 'Bujur',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            OutlinedButton.icon(
                              onPressed: _setManualCoordinates,
                              icon: const Icon(Icons.check),
                              label: const Text('Gunakan koordinat ini'),
                            ),
                          ],
                          const SizedBox(height: AppSpacing.large),
                          Text(
                            'Metode Pembayaran',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: AppSpacing.small),
                          SelectionTile(
                            label: 'Tunai',
                            supportingText:
                                'Bayar langsung ke teknisi setelah servis selesai.',
                            selected: _paymentMethod == PaymentMethod.cash,
                            leading: const Icon(Icons.payments_outlined),
                            onTap: () => setState(
                                () => _paymentMethod = PaymentMethod.cash),
                          ),
                          const SizedBox(height: AppSpacing.small),
                          SelectionTile(
                            label: 'Transfer',
                            supportingText:
                                'Lanjutkan ke iPaymu. Belum ada verifikasi webhook otomatis.',
                            selected: _paymentMethod == PaymentMethod.transfer,
                            leading: const Icon(Icons.account_balance_outlined),
                            onTap: () => setState(
                                () => _paymentMethod = PaymentMethod.transfer),
                          ),
                          const SizedBox(height: AppSpacing.large),
                          _buildSummary(),
                        ],
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                    decoration: const BoxDecoration(
                      color: AppColors.surface,
                      border: Border(
                        top: BorderSide(color: AppColors.outlineVariant),
                      ),
                    ),
                    child: SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _isLoading ? null : _createOrder,
                        child: _isLoading
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text('Pesan Sekarang'),
                      ),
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

  Widget _buildTechnicianCard() {
    final tech = widget.technician!;
    return OutlinedSurface(
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: AppColors.greenLight,
              borderRadius: BorderRadius.circular(14),
            ),
            child:
                const Icon(Icons.store, color: AppColors.greenDark, size: 26),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tech.shopName ?? 'Teknisi',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    const Icon(Icons.star,
                        size: 14, color: AppColors.statusOrange),
                    const SizedBox(width: 4),
                    Text(
                      '${tech.ratingAvg.toStringAsFixed(1)} · ${Formatters.orderCount(tech.totalOrders)}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ],
            ),
          ),
          StatusPill(
            label: tech.isOnline ? 'Online' : 'Terpilih',
            color: AppColors.green,
            icon: Icons.verified_rounded,
          ),
        ],
      ),
    );
  }

  Widget _buildSummary() {
    final priceDisplay = _selectedService == ServiceType.other
        ? 'Ditentukan teknisi'
        : Formatters.rupiah(_selectedService.defaultPrice);

    return OutlinedSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Ringkasan pesanan',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 10),
          _summaryRow('Layanan', _selectedService.label),
          const Divider(height: 16),
          _summaryRow('Estimasi jasa dasar', priceDisplay, highlight: true),
          const Divider(height: 16),
          _summaryRow('Pembayaran', _paymentMethod.label),
          const SizedBox(height: 12),
          Text(
            'Sparepart tidak termasuk estimasi ini dan hanya dipasang setelah disetujui.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  Widget _summaryRow(String label, String value, {bool highlight = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: Theme.of(context).textTheme.bodyMedium),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: highlight ? AppColors.green : AppColors.ink,
                  fontWeight: highlight ? FontWeight.w700 : FontWeight.w600,
                ),
          ),
        ),
      ],
    );
  }
}
