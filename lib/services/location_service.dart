import 'dart:async';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

enum LocationLookupFailure {
  disabled,
  denied,
  deniedForever,
  timeout,
  unavailable,
}

/// The result of a one-time location lookup.
///
/// A failed lookup is explicit so callers can provide an appropriate recovery
/// action instead of treating a display coordinate as a real device position.
class LocationLookupResult {
  final LatLng? position;
  final LocationLookupFailure? failure;

  const LocationLookupResult.position(LatLng this.position) : failure = null;

  const LocationLookupResult.disabled()
      : position = null,
        failure = LocationLookupFailure.disabled;

  const LocationLookupResult.denied()
      : position = null,
        failure = LocationLookupFailure.denied;

  const LocationLookupResult.deniedForever()
      : position = null,
        failure = LocationLookupFailure.deniedForever;

  const LocationLookupResult.timeout()
      : position = null,
        failure = LocationLookupFailure.timeout;

  const LocationLookupResult.unavailable()
      : position = null,
        failure = LocationLookupFailure.unavailable;
}

/// GPS location service wrapper
/// Handles permissions, position retrieval, and continuous tracking
class LocationService {
  StreamSubscription<Position>? _positionSubscription;
  final StreamController<LatLng> _locationController =
      StreamController<LatLng>.broadcast();

  /// Stream of location updates
  Stream<LatLng> get locationStream => _locationController.stream;

  /// Checks location access and only opens the OS prompt when requested.
  Future<bool> checkPermissions({bool requestPermission = false}) async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return false;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied && requestPermission) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        return false;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      return false;
    }

    return true;
  }

  /// Returns a typed result for a device location lookup.
  ///
  /// Callers must explicitly ask for a manual location or show a map fallback;
  /// a display default must never be passed off as the user's GPS position.
  Future<LocationLookupResult> lookupPosition({
    bool requestPermission = false,
  }) async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return const LocationLookupResult.disabled();

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied && requestPermission) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied) {
        return const LocationLookupResult.denied();
      }
      if (permission == LocationPermission.deniedForever) {
        return const LocationLookupResult.deniedForever();
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );
      return LocationLookupResult.position(
        LatLng(position.latitude, position.longitude),
      );
    } on TimeoutException {
      return const LocationLookupResult.timeout();
    } catch (_) {
      return const LocationLookupResult.unavailable();
    }
  }

  /// Returns a device position, or null when it cannot be obtained.
  ///
  /// Prefer [lookupPosition] when the UI needs to communicate why retrieval
  /// failed and offer a recovery action.
  Future<LatLng?> getCurrentPosition({bool requestPermission = false}) async {
    return (await lookupPosition(requestPermission: requestPermission))
        .position;
  }

  /// Start continuous location tracking (for technician)
  /// Updates every 3-5 seconds
  void startTracking({
    int distanceFilter = 10, // meters
  }) {
    _positionSubscription?.cancel();
    _positionSubscription = Geolocator.getPositionStream(
      locationSettings: LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: distanceFilter,
      ),
    ).listen(
      (position) {
        _locationController.add(LatLng(position.latitude, position.longitude));
      },
      onError: (error) {
        // Silent fail — keep last known position
      },
    );
  }

  /// Stop location tracking
  void stopTracking() {
    _positionSubscription?.cancel();
    _positionSubscription = null;
  }

  /// Calculate distance between two points
  double distanceBetween(LatLng from, LatLng to) {
    return Geolocator.distanceBetween(
          from.latitude,
          from.longitude,
          to.latitude,
          to.longitude,
        ) /
        1000; // Convert to km
  }

  /// Dispose streams
  void dispose() {
    stopTracking();
    _locationController.close();
  }
}
