import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/constants/enums.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/bango_mascot.dart';
import '../../../core/widgets/outlined_surface.dart';
import '../../../core/widgets/selection_tile.dart';
import '../../../features/auth/bloc/auth_bloc.dart';
import '../../../features/auth/bloc/auth_state.dart';
import '../../../models/location_model.dart';
import '../../../services/database_service.dart';
import '../../../services/location_service.dart';
import '../../../services/storage_service.dart';

/// Add UGC location screen with map pin picker and form.
class AddLocationScreen extends StatefulWidget {
  const AddLocationScreen({super.key});

  @override
  State<AddLocationScreen> createState() => _AddLocationScreenState();
}

class _AddLocationScreenState extends State<AddLocationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _addressController = TextEditingController();
  final _phoneController = TextEditingController();
  final MapController _mapController = MapController();

  LocationCategory _category = LocationCategory.tambalBan;
  LatLng _selectedPosition =
      const LatLng(ApiConstants.defaultLat, ApiConstants.defaultLng);
  bool _hasDevicePosition = false;
  bool _isLocationLoading = true;
  String? _photoUrl;
  bool _isLoading = false;
  bool _isUploading = false;

  @override
  void initState() {
    super.initState();
    _loadCurrentPosition();
  }

  Future<void> _loadCurrentPosition({bool requestPermission = false}) async {
    setState(() => _isLocationLoading = true);
    final pos = await LocationService()
        .getCurrentPosition(requestPermission: requestPermission);
    if (!mounted) return;
    setState(() {
      _isLocationLoading = false;
      if (pos != null) {
        _selectedPosition = pos;
        _hasDevicePosition = true;
      }
    });
    if (pos != null) {
      _mapController.move(pos, 16);
    }
  }

  Future<void> _pickAndUploadPhoto() async {
    setState(() => _isUploading = true);
    try {
      final url = await StorageService().pickAndUploadFromGallery();
      if (url != null && mounted) {
        setState(() => _photoUrl = url);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal upload foto: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  Future<void> _submitLocation() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final authState = context.read<AuthBloc>().state;
    if (authState is! AuthAuthenticated) return;

    setState(() => _isLoading = true);
    try {
      final location = LocationModel(
        name: _nameController.text.trim(),
        lat: _selectedPosition.latitude,
        lng: _selectedPosition.longitude,
        category: _category,
        address: _addressController.text.trim().isEmpty
            ? null
            : _addressController.text.trim(),
        phone: _phoneController.text.trim().isEmpty
            ? null
            : _phoneController.text.trim(),
        photoUrl: _photoUrl,
        addedBy: authState.user.id,
        createdAt: DateTime.now(),
      );

      await DatabaseService.instance.execute(
        '''INSERT INTO locations (name, lat, lng, category, address, phone, photo_url, added_by, status, created_at)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, 'pending', ?)''',
        [
          location.name,
          location.lat,
          location.lng,
          location.category.dbValue,
          location.address,
          location.phone,
          location.photoUrl,
          location.addedBy,
          location.createdAt.toIso8601String(),
        ],
      );

      await DatabaseService.instance.sync();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Lokasi berhasil dikirim! Menunggu review admin.'),
            backgroundColor: AppColors.success,
          ),
        );
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal mengirim lokasi: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _addressController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(title: const Text('Tambah titik lokasi')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.medium),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  OutlinedSurface(
                    color: AppColors.greenLight,
                    borderSide: BorderSide.none,
                    padding: const EdgeInsets.all(AppSpacing.medium),
                    child: Row(
                      children: [
                        const BanGoMascot(pose: BanGoPose.pointing, width: 64),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Bantu pengendara menemukan bengkel sekitar',
                                style: Theme.of(context)
                                    .textTheme
                                    .titleSmall
                                    ?.copyWith(color: AppColors.greenDark),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Titik baru masuk antrean moderasi admin (pending) sebelum tampil di peta publik.',
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(color: AppColors.greenDark),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.medium),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppSpacing.radiusLarge),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border.all(color: AppColors.outlineVariant),
                        borderRadius:
                            BorderRadius.circular(AppSpacing.radiusLarge),
                      ),
                      child: SizedBox(
                        height: 260,
                        child: Stack(
                          children: [
                            FlutterMap(
                              mapController: _mapController,
                              options: MapOptions(
                                initialCenter: _selectedPosition,
                                initialZoom: _hasDevicePosition ? 16 : 13,
                                onTap: (_, latLng) {
                                  setState(() => _selectedPosition = latLng);
                                },
                              ),
                              children: [
                                TileLayer(
                                  urlTemplate: ApiConstants.osmTileUrl,
                                  userAgentPackageName: ApiConstants.userAgent,
                                ),
                                const RichAttributionWidget(
                                  attributions: [
                                    TextSourceAttribution(
                                        'OpenStreetMap contributors'),
                                  ],
                                ),
                                MarkerLayer(
                                  markers: [
                                    Marker(
                                      point: _selectedPosition,
                                      width: 44,
                                      height: 44,
                                      child: const Icon(
                                        Icons.location_pin,
                                        color: AppColors.accentOrange,
                                        size: 42,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            Positioned(
                              right: 12,
                              bottom: 12,
                              child: FilledButton.tonalIcon(
                                onPressed: _isLocationLoading
                                    ? null
                                    : () => _loadCurrentPosition(
                                        requestPermission: true),
                                icon: _isLocationLoading
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                            strokeWidth: 2),
                                      )
                                    : const Icon(Icons.my_location),
                                label: const Text('Gunakan GPS'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  OutlinedSurface(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.touch_app_outlined,
                          size: 20,
                          color: AppColors.accentOrange,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Ketuk peta untuk menempatkan pin (${_selectedPosition.latitude.toStringAsFixed(4)}, ${_selectedPosition.longitude.toStringAsFixed(4)}).',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.medium),
                  Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _FormGroup(
                          label: 'Informasi tempat',
                          child: TextFormField(
                            controller: _nameController,
                            validator: (v) =>
                                Validators.required(v, 'Nama toko'),
                            decoration: const InputDecoration(
                              labelText: 'Nama toko / tempat *',
                              hintText: 'Contoh: Tambal Ban Pak Budi',
                              prefixIcon: Icon(Icons.store_outlined),
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.medium),
                        _FormGroup(
                          label: 'Kategori layanan *',
                          child: Column(
                            children: LocationCategory.values
                                .map(
                                  (c) => Padding(
                                    padding: const EdgeInsets.only(bottom: 8),
                                    child: SelectionTile(
                                      label: c.label,
                                      selected: _category == c,
                                      onTap: () =>
                                          setState(() => _category = c),
                                    ),
                                  ),
                                )
                                .toList(),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.medium),
                        _FormGroup(
                          label: 'Alamat & kontak (opsional)',
                          child: Column(
                            children: [
                              TextFormField(
                                controller: _addressController,
                                decoration: const InputDecoration(
                                  labelText: 'Alamat',
                                  hintText: 'Contoh: Jl. Sudirman No. 15',
                                  prefixIcon: Icon(Icons.location_on_outlined),
                                ),
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: _phoneController,
                                keyboardType: TextInputType.phone,
                                validator: (v) {
                                  if (v == null || v.trim().isEmpty) {
                                    return null;
                                  }
                                  return Validators.phone(v);
                                },
                                decoration: const InputDecoration(
                                  labelText: 'No. telepon',
                                  hintText: '08xxxxxxxxxx',
                                  prefixIcon: Icon(Icons.phone_outlined),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.medium),
                        Semantics(
                          button: true,
                          label: _photoUrl == null
                              ? 'Tambah foto tempat'
                              : 'Ganti foto tempat',
                          child: OutlinedSurface(
                            padding: EdgeInsets.zero,
                            child: InkWell(
                              onTap: _isUploading ? null : _pickAndUploadPhoto,
                              borderRadius:
                                  BorderRadius.circular(AppSpacing.radiusLarge),
                              child: SizedBox(
                                height: 132,
                                width: double.infinity,
                                child: _isUploading
                                    ? const Center(
                                        child: CircularProgressIndicator())
                                    : _photoUrl != null
                                        ? ClipRRect(
                                            borderRadius: BorderRadius.circular(
                                                AppSpacing.radiusLarge),
                                            child: Image.network(
                                              _photoUrl!,
                                              fit: BoxFit.cover,
                                            ),
                                          )
                                        : const Column(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              Icon(
                                                Icons.add_a_photo_outlined,
                                                size: 30,
                                                color: AppColors.green,
                                              ),
                                              SizedBox(height: 6),
                                              Text(
                                                'Tambah foto tempat',
                                                style: TextStyle(
                                                    fontWeight:
                                                        FontWeight.w600),
                                              ),
                                              Text(
                                                'Opsional, diunggah ke ImgBB untuk review',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color: AppColors.inkMuted,
                                                ),
                                              ),
                                            ],
                                          ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.large),
                        ElevatedButton.icon(
                          onPressed: _isLoading ? null : _submitLocation,
                          icon: _isLoading
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.send),
                          label: const Text('Kirim untuk Review'),
                        ),
                        const SizedBox(height: 24),
                      ],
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
}

class _FormGroup extends StatelessWidget {
  final String label;
  final Widget child;

  const _FormGroup({required this.label, required this.child});

  @override
  Widget build(BuildContext context) => OutlinedSurface(
        padding: const EdgeInsets.all(AppSpacing.medium),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: AppSpacing.small),
            child,
          ],
        ),
      );
}
