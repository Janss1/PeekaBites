import 'dart:async';

import 'package:geolocator/geolocator.dart';

enum LocationFailureKind {
  serviceDisabled,
  permissionDenied,
  permissionDeniedForever,
  timeout,
  unavailable,
}

class LocationFailure implements Exception {
  const LocationFailure(this.kind, this.message);

  final LocationFailureKind kind;
  final String message;

  @override
  String toString() => message;
}

class DeviceLocation {
  const DeviceLocation({required this.latitude, required this.longitude});

  final double latitude;
  final double longitude;
}

abstract interface class LocationService {
  Future<DeviceLocation> currentLocation();

  Future<bool> openSettings();
}

class GeolocatorLocationService implements LocationService {
  const GeolocatorLocationService();

  @override
  Future<DeviceLocation> currentLocation() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const LocationFailure(
        LocationFailureKind.serviceDisabled,
        'Location services are turned off. Turn them on in system settings '
        'and try again.',
      );
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.deniedForever) {
      throw const LocationFailure(
        LocationFailureKind.permissionDeniedForever,
        'Location access is blocked for PeekaBites. Enable it in system '
        'settings and try again.',
      );
    }
    if (permission == LocationPermission.denied) {
      throw const LocationFailure(
        LocationFailureKind.permissionDenied,
        'Location access is needed to find restaurants near you.',
      );
    }

    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 20),
        ),
      );
      return DeviceLocation(
        latitude: position.latitude,
        longitude: position.longitude,
      );
    } on TimeoutException {
      throw const LocationFailure(
        LocationFailureKind.timeout,
        'Could not get your location in time. Move somewhere with a clearer '
        'signal and try again.',
      );
    } on LocationServiceDisabledException {
      throw const LocationFailure(
        LocationFailureKind.serviceDisabled,
        'Location services are turned off. Turn them on in system settings '
        'and try again.',
      );
    } on PermissionDeniedException {
      throw const LocationFailure(
        LocationFailureKind.permissionDenied,
        'Location access is needed to find restaurants near you.',
      );
    }
  }

  @override
  Future<bool> openSettings() => Geolocator.openAppSettings();
}
