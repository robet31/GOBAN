import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/bango_mascot.dart';
import '../../../core/widgets/error_screen.dart';
import '../../../core/widgets/outlined_surface.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../services/geocoding_service.dart';
import '../../../services/location_service.dart';
import '../bloc/map_bloc.dart';
import '../bloc/map_event.dart';
import '../widgets/map_ui.dart';

/// Main map screen with markers, search/filter controls, FAB, and detail sheet.
class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  final MapController _mapController = MapController();
  final TextEditingController _searchController = TextEditingController();
  final StreamController<void> _tileResetController =
      StreamController<void>.broadcast();
  MapTileState _tileState = const MapTileState();
  String _searchQuery = '';
  bool _isSearchingArea = false;

  @override
  void initState() {
    super.initState();
    context.read<MapBloc>().add(const MapLoadMarkers());
  }

  @override
  void dispose() {
    _searchController.dispose();
    _tileResetController.close();
    super.dispose();
  }

  List<MarkerData> _applySearch(List<MarkerData> markers) {
    final q = _searchQuery.trim().toLowerCase();
    if (q.isEmpty) return markers;
    return markers.where((m) {
      final nameMatch = m.name.toLowerCase().contains(q);
      final serviceMatch =
          m.services?.any((s) => s.toLowerCase().contains(q)) ?? false;
      final addressMatch =
          m.locationModel?.address?.toLowerCase().contains(q) ?? false;
      return nameMatch || serviceMatch || addressMatch;
    }).toList();
  }

  Future<void> _searchAreaOnMap() async {
    final query = _searchController.text.trim();
    if (query.isEmpty) return;
    final currentState = context.read<MapBloc>().state;
    if (currentState is MapLoaded) {
      final matches = _applySearch(
          context.read<MapBloc>().getFilteredMarkers(currentState));
      if (matches.isNotEmpty) {
        final match = matches.first;
        _mapController.move(match.position, 14.5);
        context.read<MapBloc>().add(MapMarkerTapped(match));
        return;
      }
    }
    setState(() => _isSearchingArea = true);
    try {
      final results = await GeocodingService().search(query);
      if (!mounted) return;
      if (results.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content:
                Text('Area tidak ditemukan. Menampilkan filter teks lokal.'),
          ),
        );
        return;
      }
      final target = LatLng(results.first.lat, results.first.lng);
      context
          .read<MapBloc>()
          .add(MapLocationUpdated(target, source: MapLocationSource.manual));
      _mapController.move(target, 14.5);
    } finally {
      if (mounted) setState(() => _isSearchingArea = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: BlocBuilder<MapBloc, MapState>(
        builder: (context, state) {
          if (state is MapLoading) {
            return const _MapLoadingState();
          }
          if (state is MapError) {
            return ErrorScreen(
              message: state.message,
              onRetry: () =>
                  context.read<MapBloc>().add(const MapLoadMarkers()),
            );
          }
          if (state is MapLoaded) {
            final bloc = context.read<MapBloc>();
            final filteredMarkers =
                _applySearch(bloc.getFilteredMarkers(state));

            return LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth >= 720;
                final mapCanvas =
                    _buildMapStack(state, filteredMarkers, isWide);

                if (!isWide) return mapCanvas;

                return Row(
                  children: [
                    Expanded(flex: 3, child: mapCanvas),
                    const VerticalDivider(width: 1),
                    SizedBox(
                      width: 360,
                      child: _DesktopSidePanel(
                        markers: filteredMarkers,
                        selected: state.selectedMarker,
                        onSelect: (m) {
                          context.read<MapBloc>().add(MapMarkerTapped(m));
                          _mapController.move(m.position, 15);
                        },
                        onClearSelect: () => context
                            .read<MapBloc>()
                            .add(MapFilterChanged(state.filter)),
                        onOrder: (m) => context.push(
                          Routes.createOrder,
                          extra: m.technicianProfile,
                        ),
                      ),
                    ),
                  ],
                );
              },
            );
          }
          return const SizedBox.shrink();
        },
      ),
    );
  }

  Widget _buildMapStack(
    MapLoaded state,
    List<MarkerData> filteredMarkers,
    bool isWide,
  ) {
    return Stack(
      children: [
        _buildMap(state, filteredMarkers),
        SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(child: _buildTopHeader(filteredMarkers.length)),
                    const SizedBox(width: 8),
                    MapOverlayControl(
                      label: 'Filter',
                      icon: Icons.tune,
                      onPressed: () => _showFilterSheet(state.filter),
                    ),
                    const SizedBox(width: 8),
                    MapOverlayControl(
                      label: 'Muat ulang',
                      icon: Icons.refresh,
                      onPressed: () =>
                          context.read<MapBloc>().add(const MapLoadMarkers()),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _buildSearchField(),
                const SizedBox(height: 8),
                _LocationNotice(
                  onUseDeviceLocation: _useDeviceLocation,
                  onManualLocation: _showManualLocationDialog,
                  source: state.locationSource,
                ),
                if (_tileState.status != MapTileStatus.available) ...[
                  const SizedBox(height: 8),
                  _TileAvailabilityNotice(
                    state: _tileState,
                    onRetry: _retryTiles,
                  ),
                ],
              ],
            ),
          ),
        ),
        if (filteredMarkers.isEmpty)
          Positioned(
            left: 16,
            right: 16,
            bottom: 84,
            child: OutlinedSurface(
              padding: const EdgeInsets.all(12),
              color: AppColors.surface.withAlpha(245),
              child: Row(
                children: [
                  const BanGoMascot(pose: BanGoPose.thinking, width: 52),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Belum ada penyedia di area/filter ini',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Perluas jarak filter, reset pencarian, atau tambahkan titik bengkel baru.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      _searchController.clear();
                      setState(() => _searchQuery = '');
                      context
                          .read<MapBloc>()
                          .add(const MapFilterChanged(MapFilter()));
                    },
                    child: const Text('Reset'),
                  ),
                ],
              ),
            ),
          ),
        Positioned(
          right: 16,
          bottom: 20,
          child: FloatingActionButton.extended(
            heroTag: 'add-location-fab',
            onPressed: () async {
              await context.push(Routes.addLocation);
              if (mounted) {
                context.read<MapBloc>().add(const MapLoadMarkers());
              }
            },
            backgroundColor: AppColors.accentOrange,
            foregroundColor: AppColors.surface,
            icon: const Icon(Icons.add_location_alt_outlined),
            label: const Text('Tambah titik'),
          ),
        ),
        const Positioned(left: 16, bottom: 20, child: _OsmAttribution()),
        if (!isWide && state.selectedMarker != null)
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: ProviderDetailPanel(
              marker: state.selectedMarker!,
              onClose: () =>
                  context.read<MapBloc>().add(MapFilterChanged(state.filter)),
              onOrder: state.selectedMarker!.type == MarkerType.technician
                  ? () => context.push(
                        Routes.createOrder,
                        extra: state.selectedMarker!.technicianProfile,
                      )
                  : null,
            ),
          ),
      ],
    );
  }

  Widget _buildTopHeader(int markerCount) {
    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: AppColors.surface.withAlpha(248),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: AppColors.outlineVariant),
        boxShadow: AppColors.cardShadow,
      ),
      child: Row(
        children: [
          Text(
            'GO-BAN',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: AppColors.greenDark,
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(width: 8),
          Container(
            width: 6,
            height: 6,
            decoration: const BoxDecoration(
              color: AppColors.accentOrange,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '$markerCount titik',
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchField() {
    return Material(
      elevation: 2,
      shadowColor: const Color(0x14000000),
      borderRadius: BorderRadius.circular(14),
      color: AppColors.surface,
      child: TextField(
        controller: _searchController,
        textInputAction: TextInputAction.search,
        onChanged: (value) => setState(() => _searchQuery = value),
        onSubmitted: (_) => _searchAreaOnMap(),
        decoration: InputDecoration(
          hintText: 'Cari bengkel, layanan, atau area...',
          prefixIcon: const Icon(Icons.search, color: AppColors.green),
          suffixIcon: _isSearchingArea
              ? const Padding(
                  padding: EdgeInsets.all(12),
                  child: SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              : _searchQuery.isNotEmpty
                  ? IconButton(
                      tooltip: 'Hapus pencarian',
                      icon: const Icon(Icons.close),
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _searchQuery = '');
                      },
                    )
                  : IconButton(
                      tooltip: 'Cari area di peta',
                      icon: const Icon(Icons.travel_explore),
                      onPressed: _searchAreaOnMap,
                    ),
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(vertical: 14),
        ),
      ),
    );
  }

  Future<void> _useDeviceLocation() async {
    final granted = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Gunakan lokasi perangkat?'),
            content: const Text(
              'Lokasi digunakan untuk mengurutkan penyedia terdekat. Anda tetap dapat memasukkan koordinat atau mencari area secara manual.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Nanti'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Lanjutkan'),
              ),
            ],
          ),
        ) ??
        false;
    if (!granted) return;
    final position =
        await LocationService().getCurrentPosition(requestPermission: true);
    if (!mounted || position == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Lokasi perangkat tidak tersedia. Masukkan koordinat secara manual.',
            ),
          ),
        );
      }
      return;
    }
    context.read<MapBloc>().add(MapLocationUpdated(position));
    _mapController.move(position, ApiConstants.defaultZoom);
  }

  Future<void> _showManualLocationDialog() async {
    final position = await showDialog<LatLng>(
      context: context,
      builder: (_) => const _ManualCoordinatesDialog(),
    );
    if (position == null || !mounted) return;
    context
        .read<MapBloc>()
        .add(MapLocationUpdated(position, source: MapLocationSource.manual));
    _mapController.move(position, ApiConstants.defaultZoom);
  }

  void _retryTiles() {
    setState(() => _tileState = _tileState.retry());
    _tileResetController.add(null);
  }

  void _onTileFailed() {
    if (_tileState.status == MapTileStatus.unavailable) return;
    setState(() => _tileState = _tileState.failed());
  }

  void _onTileRendered() {
    if (_tileState.status == MapTileStatus.available) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _tileState.status != MapTileStatus.available) {
        setState(() => _tileState = _tileState.rendered());
      }
    });
  }

  Widget _buildMap(MapLoaded state, List<MarkerData> markers) {
    return FlutterMap(
      mapController: _mapController,
      options: MapOptions(
        initialCenter: state.userPosition,
        initialZoom: ApiConstants.defaultZoom,
        onTap: (_, __) {
          if (state.selectedMarker != null) {
            context.read<MapBloc>().add(MapFilterChanged(state.filter));
          }
        },
      ),
      children: [
        TileLayer(
          urlTemplate: ApiConstants.osmTileUrl,
          userAgentPackageName: ApiConstants.userAgent,
          reset: _tileResetController.stream,
          errorTileCallback: (_, __, ___) => _onTileFailed(),
          tileBuilder: (_, tileWidget, tile) {
            if (tile.readyToDisplay && !tile.loadError) _onTileRendered();
            return tileWidget;
          },
        ),
        MarkerLayer(
          markers: [
            if (state.locationSource != MapLocationSource.mapFallback)
              Marker(
                point: state.userPosition,
                width: 24,
                height: 24,
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.info,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 3),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.info.withAlpha(80),
                        blurRadius: 10,
                        spreadRadius: 3,
                      ),
                    ],
                  ),
                ),
              ),
            ...markers.map((m) => _buildMarker(m)),
          ],
        ),
        const RichAttributionWidget(
          attributions: [TextSourceAttribution('OpenStreetMap contributors')],
        ),
      ],
    );
  }

  Marker _buildMarker(MarkerData data) {
    return Marker(
      point: data.position,
      width: 48,
      height: 48,
      child: GestureDetector(
        onTap: () {
          context.read<MapBloc>().add(MapMarkerTapped(data));
        },
        child: Center(child: MapProviderMarker(marker: data)),
      ),
    );
  }

  void _showFilterSheet(MapFilter currentFilter) {
    showModalBottomSheet(
      context: context,
      builder: (_) => _FilterSheet(initialFilter: currentFilter),
    );
  }
}

class _DesktopSidePanel extends StatelessWidget {
  final List<MarkerData> markers;
  final MarkerData? selected;
  final ValueChanged<MarkerData> onSelect;
  final VoidCallback onClearSelect;
  final ValueChanged<MarkerData> onOrder;

  const _DesktopSidePanel({
    required this.markers,
    required this.selected,
    required this.onSelect,
    required this.onClearSelect,
    required this.onOrder,
  });

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.canvas,
      child: SafeArea(
        child: selected != null
            ? SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: ProviderDetailPanel(
                  marker: selected!,
                  margin: EdgeInsets.zero,
                  onClose: onClearSelect,
                  onOrder: selected!.type == MarkerType.technician
                      ? () => onOrder(selected!)
                      : null,
                ),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      'Penyedia di peta (${markers.length})',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: markers.isEmpty
                        ? const Center(
                            child: Padding(
                              padding: EdgeInsets.all(24),
                              child: BanGoMascot(
                                pose: BanGoPose.thinking,
                                width: 120,
                              ),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.all(16),
                            itemCount: markers.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final item = markers[index];
                              return OutlinedSurface(
                                padding: const EdgeInsets.all(12),
                                child: InkWell(
                                  onTap: () => onSelect(item),
                                  child: Row(
                                    children: [
                                      Icon(
                                        item.type == MarkerType.technician
                                            ? Icons.build_circle_outlined
                                            : Icons.place_outlined,
                                        color:
                                            item.type == MarkerType.technician
                                                ? AppColors.green
                                                : AppColors.accentOrange,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              item.name,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .titleSmall,
                                            ),
                                            if (item.distanceKm != null)
                                              Text(
                                                Formatters.distanceKm(
                                                    item.distanceKm!),
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .bodySmall,
                                              ),
                                          ],
                                        ),
                                      ),
                                      StatusPill(
                                        label:
                                            item.type == MarkerType.technician
                                                ? 'Teknisi'
                                                : 'Titik',
                                        color:
                                            item.type == MarkerType.technician
                                                ? AppColors.green
                                                : AppColors.accentOrange,
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _MapLoadingState extends StatelessWidget {
  const _MapLoadingState();

  @override
  Widget build(BuildContext context) => const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 12),
            Text('Memuat penyedia di sekitar Anda...'),
          ],
        ),
      );
}

class _LocationNotice extends StatelessWidget {
  final VoidCallback onUseDeviceLocation;
  final VoidCallback onManualLocation;
  final MapLocationSource source;

  const _LocationNotice({
    required this.onUseDeviceLocation,
    required this.onManualLocation,
    required this.source,
  });

  @override
  Widget build(BuildContext context) => MapStatusNotice(
        icon: source == MapLocationSource.mapFallback
            ? Icons.location_off_outlined
            : Icons.my_location_outlined,
        message: source == MapLocationSource.mapFallback
            ? 'Tampilan awal Jakarta, bukan lokasi Anda.'
            : source == MapLocationSource.manual
                ? 'Lokasi manual dipilih.'
                : 'Lokasi perangkat digunakan untuk mengurutkan hasil terdekat.',
        actionLabel: 'Ubah',
        onAction: source == MapLocationSource.device
            ? onManualLocation
            : onUseDeviceLocation,
      );
}

class _TileAvailabilityNotice extends StatelessWidget {
  final MapTileState state;
  final VoidCallback onRetry;

  const _TileAvailabilityNotice({
    required this.state,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) => MapStatusNotice(
        icon: Icons.map_outlined,
        message: state.message,
        actionLabel: 'Coba lagi',
        onAction: state.status == MapTileStatus.retrying ? null : onRetry,
      );
}

class _OsmAttribution extends StatelessWidget {
  const _OsmAttribution();

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Peta oleh OpenStreetMap contributors',
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          decoration: BoxDecoration(
            color: Colors.white.withAlpha(235),
            border: Border.all(color: AppColors.outlineVariant),
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Text(
            '© OpenStreetMap',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
          ),
        ),
      );
}

class _ManualCoordinatesDialog extends StatefulWidget {
  const _ManualCoordinatesDialog();

  @override
  State<_ManualCoordinatesDialog> createState() =>
      _ManualCoordinatesDialogState();
}

class _ManualCoordinatesDialogState extends State<_ManualCoordinatesDialog> {
  final _latitudeController = TextEditingController();
  final _longitudeController = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _latitudeController.dispose();
    _longitudeController.dispose();
    super.dispose();
  }

  void _submit() {
    final latitude = double.tryParse(_latitudeController.text.trim());
    final longitude = double.tryParse(_longitudeController.text.trim());
    if (latitude == null ||
        longitude == null ||
        latitude < -90 ||
        latitude > 90 ||
        longitude < -180 ||
        longitude > 180) {
      setState(() =>
          _error = 'Masukkan koordinat lintang -90..90 dan bujur -180..180.');
      return;
    }
    Navigator.pop(context, LatLng(latitude, longitude));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Pilih lokasi manual'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Masukkan koordinat yang diketahui untuk mengubah titik pada peta.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _latitudeController,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
                signed: true,
              ),
              decoration:
                  const InputDecoration(labelText: 'Lintang (latitude)'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _longitudeController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
                signed: true,
              ),
              onSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                labelText: 'Bujur (longitude)',
                errorText: _error,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: _submit,
            child: const Text('Gunakan titik ini'),
          ),
        ],
      );
}

class _FilterSheet extends StatefulWidget {
  final MapFilter initialFilter;
  const _FilterSheet({required this.initialFilter});

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late double _maxDistance;
  late double _minRating;

  @override
  void initState() {
    super.initState();
    _maxDistance = (widget.initialFilter.maxDistanceKm ?? 10).clamp(1, 20);
    _minRating = (widget.initialFilter.minRating ?? 0).clamp(0, 5);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Filter peta',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ),
              TextButton(
                onPressed: () {
                  context
                      .read<MapBloc>()
                      .add(const MapFilterChanged(MapFilter()));
                  Navigator.pop(context);
                },
                child: const Text('Reset'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text('Jarak Maksimal: ${_maxDistance.toStringAsFixed(0)} km'),
          Slider(
            value: _maxDistance,
            min: 1,
            max: 20,
            divisions: 19,
            activeColor: AppColors.green,
            onChanged: (v) => setState(() => _maxDistance = v),
          ),
          const SizedBox(height: 12),
          Text('Rating Minimal: ${_minRating.toStringAsFixed(1)}'),
          Slider(
            value: _minRating,
            min: 0,
            max: 5,
            divisions: 10,
            activeColor: AppColors.green,
            onChanged: (v) => setState(() => _minRating = v),
          ),
          const SizedBox(height: 12),
          OutlinedSurface(
            color: AppColors.greenLight,
            borderSide: BorderSide.none,
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                const Icon(Icons.info_outline,
                    size: 18, color: AppColors.green),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Filter saat ini mendukung radius 1–20 km dan rating minimum 0–5.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppColors.greenDark,
                        ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () {
                context.read<MapBloc>().add(MapFilterChanged(MapFilter(
                      maxDistanceKm: _maxDistance,
                      minRating: _minRating > 0 ? _minRating : null,
                    )));
                Navigator.pop(context);
              },
              child: const Text('Terapkan Filter'),
            ),
          ),
        ],
      ),
    );
  }
}
