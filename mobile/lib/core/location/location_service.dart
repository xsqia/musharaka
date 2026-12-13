import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../../features/auth/application/auth_controller.dart';

/// Damascus city centre: used when neither the device nor the profile has a location.
const defaultLocation = LatLng(33.5138, 36.2765);

class LocationService {
  Future<LatLng?> currentPosition() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return null;
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
        return null;
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(timeLimit: Duration(seconds: 10)),
      );
      return LatLng(position.latitude, position.longitude);
    } catch (_) {
      return null;
    }
  }
}

final locationServiceProvider = Provider<LocationService>((ref) => LocationService());

/// Best known location: device GPS, then the profile, then the default city.
final currentLocationProvider = FutureProvider<LatLng>((ref) async {
  final device = await ref.watch(locationServiceProvider).currentPosition();
  if (device != null) return device;
  return ref.watch(currentUserProvider)?.location ?? defaultLocation;
});
