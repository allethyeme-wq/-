import 'package:geolocator/geolocator.dart';

enum LocationOutcome { ok, denied, deniedForever, serviceOff, failed }

class LocationResult {
  const LocationResult(this.outcome, {this.lat, this.lng});
  final LocationOutcome outcome;
  final double? lat;
  final double? lng;
}

/// Optional GPS lookup. The app never requires it: manual city choice always works.
abstract class LocationProvider {
  Future<LocationResult> current();
}

class GeolocatorProvider implements LocationProvider {
  @override
  Future<LocationResult> current() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return const LocationResult(LocationOutcome.serviceOff);
      }
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
      if (perm == LocationPermission.deniedForever) return const LocationResult(LocationOutcome.deniedForever);
      if (perm == LocationPermission.denied) return const LocationResult(LocationOutcome.denied);
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.low, timeLimit: Duration(seconds: 20)),
      );
      return LocationResult(LocationOutcome.ok, lat: pos.latitude, lng: pos.longitude);
    } catch (_) {
      return const LocationResult(LocationOutcome.failed);
    }
  }
}
