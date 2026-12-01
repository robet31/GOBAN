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
import '../../../core/utils/validators.dart';
import '../../../core/widgets/bango_mascot.dart';
import '../../../core/widgets/outlined_surface.dart';
import '../../../core/widgets/selection_tile.dart';
import '../../../core/widgets/upload_tile.dart';
import '../../../features/auth/bloc/auth_bloc.dart';
import '../../../features/auth/bloc/auth_event.dart';
import '../../../features/auth/bloc/auth_state.dart';
import '../../../models/technician_profile.dart';
import '../../../services/location_service.dart';
import '../../../services/storage_service.dart';

/// Multi-step technician registration form (3 steps).
class TechnicianRegisterScreen extends StatefulWidget {
  const TechnicianRegisterScreen({super.key, this.locationService});

  final LocationService? locationService;

  @override
  State<TechnicianRegisterScreen> createState() =>
      _TechnicianRegisterScreenState();
}

class _TechnicianRegisterScreenState extends State<TechnicianRegisterScreen> {
  static const _neutralMapCenter = LatLng(0, 0);

  int _currentStep = 0;
  final _shopInfoFormKey = GlobalKey<FormState>();
  final _servicesFormKey = GlobalKey<FormState>();

  // Step 1: Shop info
  final _shopNameController = TextEditingController();
  final _addressController = TextEditingController();
  LatLng? _shopPosition;
  late final LocationService _locationService;
  LocationLookupFailure? _locationFailure;
  String? _locationError;
  bool _isLocationLoading = true;
  bool _isManualLocationMode = false;

  // Step 2: Services
  final List<String> _selectedServices = [];
  final _priceController = TextEditingController(text: '15000');
  String? _servicesError;

  // Step 3: Documents
  String? _ktpUrl;
  String? _simUrl;
  String? _stnkUrl;
  String? _shopPhotoUrl;
  String? _uploadingLabel;
  final Map<String, String> _uploadErrors = {};

  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _locationService = widget.locationService ?? LocationService();
    _loadPosition();
  }

  Future<void> _loadPosition({bool requestPermission = false}) async {
    setState(() {
      _isLocationLoading = true;
      _locationFailure = null;
      _locationError = null;
    });
    final result = await _locationService.lookupPosition(
      requestPermission: requestPermission,
    );
    if (!mounted) return;
    setState(() {
      _isLocationLoading = false;
      _shopPosition = result.position;
      _locationFailure = result.failure;
      _isManualLocationMode = false;
    });
  }

  void _selectManualLocation() {
    setState(() {
      // A neutral viewport is only a viewport, never a location submission.
      _shopPosition = null;
      _locationFailure = null;
      _locationError = null;
      _isManualLocationMode = true;
    });
  }

  Future<String?> _uploadDocument(String label) async {
    setState(() {
      _uploadingLabel = label;
      _uploadErrors.remove(label);
    });
    try {
      return await StorageService().pickAndUploadFromGallery();
    } catch (_) {
      if (mounted) {
        setState(() => _uploadErrors[label] = 'Gagal upload $label');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal upload $label')),
        );
      }
      return null;
    } finally {
      if (mounted) setState(() => _uploadingLabel = null);
    }
  }

  bool _validateShopInfo() {
    final isValid = _shopInfoFormKey.currentState?.validate() ?? false;
    if (_shopPosition == null) {
      setState(() => _locationError = 'Tentukan lokasi toko pada peta');
      return false;
    }
    if (_locationError != null) setState(() => _locationError = null);
    return isValid;
  }

  String _locationFailureMessage(LocationLookupFailure failure) {
    return switch (failure) {
      LocationLookupFailure.disabled =>
        'Layanan lokasi perangkat dimatikan. Aktifkan lalu coba lagi, atau tentukan pin toko secara manual.',
      LocationLookupFailure.denied =>
        'Izin lokasi belum diberikan. Gunakan tombol di bawah untuk memintanya lagi, atau tentukan pin toko secara manual.',
      LocationLookupFailure.deniedForever =>
        'Izin lokasi diblokir di perangkat. Atur izin aplikasi lalu coba lagi, atau tentukan pin toko secara manual.',
      LocationLookupFailure.timeout =>
        'Waktu mengambil lokasi habis. Periksa sinyal lalu coba lagi, atau tentukan pin toko secara manual.',
      LocationLookupFailure.unavailable =>
        'Lokasi perangkat belum tersedia. Coba lagi atau tentukan pin toko secara manual.',
    };
  }

  bool _validateServices() {
    final isValid = _servicesFormKey.currentState?.validate() ?? false;
    final servicesError =
        _selectedServices.isEmpty ? 'Pilih minimal satu layanan' : null;
    setState(() => _servicesError = servicesError);
    return isValid && servicesError == null;
  }

  String? _validatePrice(String? value) {
    final trimmedValue = value?.trim() ?? '';
    if (trimmedValue.isEmpty) return Validators.price(trimmedValue);

    if (!RegExp(r'^\d+(?:\.\d{3})*$').hasMatch(trimmedValue)) {
      return 'Harga harus berupa angka positif';
    }
    return Validators.price(trimmedValue.replaceAll('.', ''));
  }

  bool _validateCurrentStep() {
    return switch (_currentStep) {
      0 => _validateShopInfo(),
      1 => _validateServices(),
      _ => true,
    };
  }

  Future<void> _submitRegistration() async {
    final authState = context.read<AuthBloc>().state;
    if (authState is! AuthAuthenticated) return;

    if (_shopNameController.text.trim().isEmpty || _shopPosition == null) {
      setState(() => _currentStep = 0);
      _validateShopInfo();
      return;
    }
    if (_selectedServices.isEmpty) {
      setState(() => _currentStep = 1);
      _validateServices();
      return;
    }

    setState(() => _isLoading = true);

    try {
      context.read<AuthBloc>().add(
            AuthTechnicianApplicationRequested(
              TechnicianProfile(
                id: authState.user.id,
                shopName: _shopNameController.text.trim(),
                lat: _shopPosition!.latitude,
                lng: _shopPosition!.longitude,
                address: _addressController.text.trim(),
                services: _selectedServices,
                priceEstimate: int.parse(
                  _priceController.text.replaceAll(RegExp(r'[^\d]'), ''),
                ),
                ktpUrl: _ktpUrl,
                simUrl: _simUrl,
                stnkUrl: _stnkUrl,
                shopPhotoUrl: _shopPhotoUrl,
                createdAt: DateTime.now(),
              ),
            ),
          );
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _shopNameController.dispose();
    _addressController.dispose();
    _priceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(title: const Text('Daftar Teknisi / Mitra')),
      body: BlocListener<AuthBloc, AuthState>(
        listener: (context, state) {
          if (_isLoading &&
              state is AuthAuthenticated &&
              state.user.role == UserRole.technician) {
            context.go(Routes.verificationPending);
          } else if (state is AuthError) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.message),
                backgroundColor: AppColors.error,
              ),
            );
          }
          if (state is! AuthLoading && mounted) {
            setState(() => _isLoading = false);
          }
        },
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.medium),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    OutlinedSurface(
                      color: AppColors.greenLight,
                      borderSide: BorderSide.none,
                      padding: const EdgeInsets.all(AppSpacing.medium),
                      child: Row(
                        children: [
                          const BanGoMascot(
                            pose: BanGoPose.checklist,
                            width: 64,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Lengkapi profil mitra',
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium
                                      ?.copyWith(color: AppColors.greenDark),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Informasi ini ditinjau admin sebelum Anda dapat menerima order.',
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
                    _RegistrationProgress(currentStep: _currentStep),
                    const SizedBox(height: AppSpacing.large),
                    if (_currentStep == 0)
                      Form(
                        key: _shopInfoFormKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Informasi toko',
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            const SizedBox(height: AppSpacing.medium),
                            TextFormField(
                              controller: _shopNameController,
                              decoration: const InputDecoration(
                                labelText: 'Nama Toko',
                                prefixIcon: Icon(Icons.store_outlined),
                              ),
                              validator: Validators.shopName,
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _addressController,
                              decoration: const InputDecoration(
                                labelText: 'Alamat',
                                prefixIcon: Icon(Icons.location_on_outlined),
                              ),
                              validator: (value) =>
                                  Validators.required(value, 'Alamat'),
                            ),
                            const SizedBox(height: AppSpacing.medium),
                            _buildLocationPicker(),
                            if (_locationError != null) ...[
                              const SizedBox(height: AppSpacing.xSmall),
                              Text(
                                _locationError!,
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.error,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    if (_currentStep == 1)
                      Form(
                        key: _servicesFormKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Layanan dan tarif',
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            const SizedBox(height: AppSpacing.xSmall),
                            Text(
                              'Pilih layanan yang siap Anda tangani.',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(color: AppColors.inkMuted),
                            ),
                            const SizedBox(height: AppSpacing.medium),
                            ...ServiceType.values
                                .where((s) => s != ServiceType.other)
                                .map(
                                  (s) => Padding(
                                    padding: const EdgeInsets.only(
                                        bottom: AppSpacing.small),
                                    child: SelectionTile(
                                      label: s.label,
                                      supportingText:
                                          'Estimasi ${Formatters.rupiah(s.defaultPrice)}',
                                      selected:
                                          _selectedServices.contains(s.dbValue),
                                      onTap: () {
                                        setState(() {
                                          if (!_selectedServices
                                              .contains(s.dbValue)) {
                                            _selectedServices.add(s.dbValue);
                                          } else {
                                            _selectedServices.remove(s.dbValue);
                                          }
                                          if (_selectedServices.isNotEmpty) {
                                            _servicesError = null;
                                          }
                                        });
                                      },
                                    ),
                                  ),
                                ),
                            if (_servicesError != null)
                              Padding(
                                padding: const EdgeInsets.only(left: 12),
                                child: Text(
                                  _servicesError!,
                                  style: TextStyle(
                                    color: Theme.of(context).colorScheme.error,
                                  ),
                                ),
                              ),
                            const SizedBox(height: AppSpacing.medium),
                            TextFormField(
                              controller: _priceController,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Harga Dasar (Rp)',
                                prefixIcon: Icon(Icons.payments_outlined),
                              ),
                              validator: _validatePrice,
                            ),
                          ],
                        ),
                      ),
                    if (_currentStep == 2)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Dokumen pendukung',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: AppSpacing.xSmall),
                          Text(
                            'Upload dokumen untuk verifikasi. Anda dapat menggantinya sebelum dikirim.',
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(color: AppColors.inkMuted),
                          ),
                          const SizedBox(height: AppSpacing.medium),
                          UploadTile(
                            label: 'KTP',
                            supportingText: _ktpUrl == null
                                ? 'Identitas pemilik atau teknisi'
                                : 'Berhasil diunggah',
                            isLoading: _uploadingLabel == 'KTP',
                            isComplete: _ktpUrl != null,
                            errorText: _uploadErrors['KTP'],
                            onTap: () async {
                              final url = await _uploadDocument('KTP');
                              if (url != null && mounted) {
                                setState(() => _ktpUrl = url);
                              }
                            },
                          ),
                          const SizedBox(height: AppSpacing.small),
                          UploadTile(
                            label: 'SIM',
                            supportingText: _simUrl == null
                                ? 'Surat izin mengemudi'
                                : 'Berhasil diunggah',
                            isLoading: _uploadingLabel == 'SIM',
                            isComplete: _simUrl != null,
                            errorText: _uploadErrors['SIM'],
                            onTap: () async {
                              final url = await _uploadDocument('SIM');
                              if (url != null && mounted) {
                                setState(() => _simUrl = url);
                              }
                            },
                          ),
                          const SizedBox(height: AppSpacing.small),
                          UploadTile(
                            label: 'STNK',
                            supportingText: _stnkUrl == null
                                ? 'Surat tanda nomor kendaraan'
                                : 'Berhasil diunggah',
                            isLoading: _uploadingLabel == 'STNK',
                            isComplete: _stnkUrl != null,
                            errorText: _uploadErrors['STNK'],
                            onTap: () async {
                              final url = await _uploadDocument('STNK');
                              if (url != null && mounted) {
                                setState(() => _stnkUrl = url);
                              }
                            },
                          ),
                          const SizedBox(height: AppSpacing.small),
                          UploadTile(
                            label: 'Foto Toko',
                            supportingText: _shopPhotoUrl == null
                                ? 'Tampak depan atau area layanan'
                                : 'Berhasil diunggah',
                            isLoading: _uploadingLabel == 'Foto Toko',
                            isComplete: _shopPhotoUrl != null,
                            errorText: _uploadErrors['Foto Toko'],
                            onTap: () async {
                              final url = await _uploadDocument('Foto Toko');
                              if (url != null && mounted) {
                                setState(() => _shopPhotoUrl = url);
                              }
                            },
                          ),
                          const SizedBox(height: AppSpacing.medium),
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
                                    'Dokumen pada versi ini diunggah ke layanan ImgBB eksternal, bukan penyimpanan privat.',
                                    style:
                                        Theme.of(context).textTheme.bodySmall,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    const SizedBox(height: AppSpacing.large),
                    Row(
                      children: [
                        if (_currentStep > 0) ...[
                          Expanded(
                            child: OutlinedButton(
                              onPressed: _isLoading
                                  ? null
                                  : () => setState(() => _currentStep--),
                              child: const Text('Kembali'),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.small),
                        ],
                        Expanded(
                          flex: 2,
                          child: ElevatedButton(
                            onPressed: _isLoading
                                ? null
                                : () {
                                    if (!_validateCurrentStep()) return;
                                    if (_currentStep < 2) {
                                      setState(() => _currentStep++);
                                    } else {
                                      _submitRegistration();
                                    }
                                  },
                            child: _isLoading && _currentStep == 2
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : Text(_currentStep == 2
                                    ? 'Kirim pendaftaran'
                                    : 'Lanjut'),
                          ),
                        ),
                      ],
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

  Widget _buildLocationPicker() {
    if (_isLocationLoading) {
      return const SizedBox(
        height: 200,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: AppSpacing.small),
              Text('Menentukan lokasi toko...'),
            ],
          ),
        ),
      );
    }

    if (_locationFailure != null) {
      return Semantics(
        container: true,
        label: 'Lokasi belum tersedia',
        child: OutlinedSurface(
          color: AppColors.surfaceMuted,
          padding: const EdgeInsets.all(AppSpacing.medium),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.location_off, color: AppColors.warning),
              const SizedBox(height: AppSpacing.small),
              Text(
                'Lokasi belum tersedia',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.xSmall),
              Text(_locationFailureMessage(_locationFailure!)),
              const SizedBox(height: AppSpacing.medium),
              Wrap(
                spacing: AppSpacing.small,
                runSpacing: AppSpacing.small,
                children: [
                  ElevatedButton.icon(
                    onPressed: () => _loadPosition(requestPermission: true),
                    icon: const Icon(Icons.my_location),
                    label: const Text('Gunakan lokasi saat ini'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _selectManualLocation,
                    icon: const Icon(Icons.map_outlined),
                    label: const Text('Pilih lokasi manual'),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    final hasSelectedPin = _shopPosition != null;
    final mapLabel = _isManualLocationMode
        ? 'Peta lokasi netral - ketuk peta untuk menetapkan pin toko'
        : 'Pin lokasi toko dipilih. Ketuk peta untuk mengubahnya';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(mapLabel, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: AppSpacing.xSmall),
        Semantics(
          container: true,
          label: mapLabel,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppSpacing.radiusLarge),
            child: SizedBox(
              height: 200,
              child: FlutterMap(
                options: MapOptions(
                  initialCenter: _shopPosition ?? _neutralMapCenter,
                  initialZoom: hasSelectedPin ? 15 : 2,
                  onTap: (_, latLng) {
                    setState(() {
                      _shopPosition = latLng;
                      _locationError = null;
                    });
                  },
                ),
                children: [
                  TileLayer(
                    urlTemplate: ApiConstants.osmTileUrl,
                    userAgentPackageName: ApiConstants.userAgent,
                  ),
                  if (hasSelectedPin)
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: _shopPosition!,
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
        ),
      ],
    );
  }
}

class _RegistrationProgress extends StatelessWidget {
  final int currentStep;

  const _RegistrationProgress({required this.currentStep});

  @override
  Widget build(BuildContext context) {
    const labels = ['Info toko', 'Layanan', 'Dokumen'];
    return Semantics(
      label: 'Tahap ${currentStep + 1} dari 3: ${labels[currentStep]}',
      child: Column(
        children: [
          LinearProgressIndicator(
            value: (currentStep + 1) / 3,
            minHeight: 6,
            borderRadius: BorderRadius.circular(99),
          ),
          const SizedBox(height: 10),
          Row(
            children: List.generate(labels.length, (index) {
              final isCurrent = index == currentStep;
              final isComplete = index < currentStep;
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(
                    right: index == labels.length - 1 ? 0 : AppSpacing.small,
                  ),
                  child: OutlinedSurface(
                    padding: const EdgeInsets.all(AppSpacing.small),
                    color: isCurrent ? AppColors.greenLight : AppColors.surface,
                    borderSide: BorderSide(
                      color: isCurrent
                          ? AppColors.green
                          : AppColors.outlineVariant,
                      width: isCurrent ? 1.5 : 1,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          isComplete
                              ? Icons.check_circle
                              : isCurrent
                                  ? Icons.radio_button_checked
                                  : Icons.circle_outlined,
                          size: 16,
                          color: isComplete || isCurrent
                              ? AppColors.green
                              : AppColors.inkMuted,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            '${index + 1}. ${labels[index]}',
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.labelMedium,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}
