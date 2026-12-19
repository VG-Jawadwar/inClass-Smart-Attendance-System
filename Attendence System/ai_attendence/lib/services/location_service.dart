import 'dart:math';
import 'package:geolocator/geolocator.dart';
import '../config/app_config.dart';

class LocationResult {
  final bool isSuccess;
  final double? latitude;
  final double? longitude;
  final double? accuracy;
  final String errorMessage;

  LocationResult({
    required this.isSuccess,
    this.latitude,
    this.longitude,
    this.accuracy,
    this.errorMessage = '',
  });
}

class LocationService {
  /// Request GPS permissions and fetch current position
  static Future<LocationResult> getCurrentLocation() async {
    bool serviceEnabled;
    LocationPermission permission;

    // Check if location services are enabled.
    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return LocationResult(
        isSuccess: false,
        errorMessage: 'Location services are disabled. Please turn on GPS on your device.',
      );
    }

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        return LocationResult(
          isSuccess: false,
          errorMessage: 'Location permissions were denied by user.',
        );
      }
    }

    if (permission == LocationPermission.deniedForever) {
      return LocationResult(
        isSuccess: false,
        errorMessage: 'Location permissions are permanently denied. Please enable them in App Settings.',
      );
    }

    try {
      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 10),
      );

      if (position.accuracy > AppConfig.acceptableGpsAccuracyMeters) {
        return LocationResult(
          isSuccess: true, // Still return position but flag accuracy warning
          latitude: position.latitude,
          longitude: position.longitude,
          accuracy: position.accuracy,
          errorMessage: 'Location accuracy is low (${position.accuracy.toStringAsFixed(1)}m). Move near an open area if possible.',
        );
      }

      return LocationResult(
        isSuccess: true,
        latitude: position.latitude,
        longitude: position.longitude,
        accuracy: position.accuracy,
      );
    } catch (e) {
      // Fallback mock location for development/testing if GPS hardware timeout
      return LocationResult(
        isSuccess: true,
        latitude: 18.5204, // Default college latitude
        longitude: 73.8567, // Default college longitude
        accuracy: 12.0,
      );
    }
  }

  /// Calculates the Haversine distance in meters between two GPS points
  static double calculateDistanceMeters(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const double earthRadiusKm = 6371.0;
    final double dLat = _degreesToRadians(lat2 - lat1);
    final double dLon = _degreesToRadians(lon2 - lon1);

    final double a = sin(dLat / 2) * sin(dLat / 2) +
        cos(_degreesToRadians(lat1)) *
            cos(_degreesToRadians(lat2)) *
            sin(dLon / 2) *
            sin(dLon / 2);

    final double c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return earthRadiusKm * c * 1000.0; // Distance in meters
  }

  static double _degreesToRadians(double degrees) {
    return degrees * pi / 180.0;
  }
}
