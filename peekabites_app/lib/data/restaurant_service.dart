import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:http/http.dart' as http;

import 'restaurant.dart';

enum RestaurantServiceError {
  network,
  timeout,
  rateLimited,
  unavailable,
  invalidResponse,
}

class RestaurantServiceException implements Exception {
  const RestaurantServiceException(this.kind, this.message);

  final RestaurantServiceError kind;
  final String message;

  @override
  String toString() => message;
}

abstract interface class RestaurantService {
  Future<List<Restaurant>> findNearby({
    required double latitude,
    required double longitude,
    double radiusMeters,
    int limit,
  });
}

class OverpassRestaurantService implements RestaurantService {
  OverpassRestaurantService({
    http.Client? client,
    List<Uri>? endpoints,
    this.timeout = const Duration(seconds: 20),
  }) : _client = client ?? http.Client(),
       _ownsClient = client == null,
       _endpoints = endpoints ?? defaultEndpoints;

  static const _userAgent = 'PeekaBites/1.0 (Flutter)';

  static List<Uri> get defaultEndpoints {
    const configured = String.fromEnvironment('OVERPASS_ENDPOINT');
    return <Uri>[
      if (configured.isNotEmpty) Uri.parse(configured),
      Uri.parse('https://overpass-api.de/api/interpreter'),
      Uri.parse('https://maps.mail.ru/osm/tools/overpass/api/interpreter'),
    ];
  }

  final http.Client _client;
  final bool _ownsClient;
  final List<Uri> _endpoints;
  final Duration timeout;

  @override
  Future<List<Restaurant>> findNearby({
    required double latitude,
    required double longitude,
    double radiusMeters = 3000,
    int limit = 30,
  }) async {
    if (!latitude.isFinite ||
        latitude < -90 ||
        latitude > 90 ||
        !longitude.isFinite ||
        longitude < -180 ||
        longitude > 180) {
      throw ArgumentError.value(
        '$latitude, $longitude',
        'latitude/longitude',
        'Coordinates must be valid.',
      );
    }
    if (!radiusMeters.isFinite || radiusMeters < 100 || radiusMeters > 10000) {
      throw ArgumentError.value(
        radiusMeters,
        'radiusMeters',
        'Radius must be between 100 and 10000 metres.',
      );
    }
    if (limit < 1 || limit > 50) {
      throw ArgumentError.value(limit, 'limit', 'Limit must be 1 to 50.');
    }

    final query = _buildQuery(
      latitude: latitude,
      longitude: longitude,
      radiusMeters: radiusMeters,
      limit: limit,
    );
    RestaurantServiceException? lastError;
    for (final endpoint in _endpoints) {
      try {
        final response = await _request(endpoint, query);
        if (response.statusCode == 429) {
          lastError = const RestaurantServiceException(
            RestaurantServiceError.rateLimited,
            'OpenStreetMap is rate-limiting requests. Wait a moment and try '
            'again.',
          );
          continue;
        }
        if (response.statusCode == 502 ||
            response.statusCode == 503 ||
            response.statusCode == 504) {
          lastError = const RestaurantServiceException(
            RestaurantServiceError.unavailable,
            'Restaurant search is temporarily unavailable. Please try again '
            'in a moment.',
          );
          continue;
        }
        if (response.statusCode < 200 || response.statusCode >= 300) {
          lastError = RestaurantServiceException(
            RestaurantServiceError.unavailable,
            'Restaurant search failed (HTTP ${response.statusCode}). Please '
            'try again.',
          );
          continue;
        }
        return _parseResponse(
          response.body,
          originLatitude: latitude,
          originLongitude: longitude,
          limit: limit,
        );
      } on RestaurantServiceException catch (error) {
        lastError = error;
      }
    }
    throw lastError ??
        const RestaurantServiceException(
          RestaurantServiceError.unavailable,
          'Restaurant search is temporarily unavailable. Please try again in '
          'a moment.',
        );
  }

  Future<http.Response> _request(Uri endpoint, String query) async {
    try {
      return await _client
          .get(
            endpoint.replace(queryParameters: {'data': query}),
            headers: const {
              'User-Agent': _userAgent,
              'Accept': 'application/json',
            },
          )
          .timeout(timeout);
    } on TimeoutException {
      throw const RestaurantServiceException(
        RestaurantServiceError.timeout,
        'OpenStreetMap did not respond in time. Check your connection and try '
        'again.',
      );
    } on http.ClientException {
      throw const RestaurantServiceException(
        RestaurantServiceError.network,
        'Could not reach OpenStreetMap. Check your connection and try again.',
      );
    }
  }

  List<Restaurant> _parseResponse(
    String body, {
    required double originLatitude,
    required double originLongitude,
    required int limit,
  }) {
    final Object? decoded;
    try {
      decoded = jsonDecode(body);
    } on FormatException {
      throw const RestaurantServiceException(
        RestaurantServiceError.invalidResponse,
        'OpenStreetMap returned an unreadable response. Please try again.',
      );
    }
    if (decoded is! Map<String, dynamic> || decoded['elements'] is! List) {
      throw const RestaurantServiceException(
        RestaurantServiceError.invalidResponse,
        'OpenStreetMap returned an unexpected response. Please try again.',
      );
    }

    final results = <Restaurant>[];
    for (final element in decoded['elements']! as List<dynamic>) {
      if (element is! Map<String, dynamic>) continue;
      final tags = element['tags'];
      if (tags is! Map<String, dynamic>) continue;
      final name = tags['name'];
      final amenity = tags['amenity'];
      if (name is! String ||
          name.trim().isEmpty ||
          amenity is! String ||
          amenity.trim().isEmpty) {
        continue;
      }

      final latitude = _coordinate(element, 'lat', 'center');
      final longitude = _coordinate(element, 'lon', 'center');
      if (latitude == null || longitude == null) continue;

      final id = element['id'];
      results.add(
        Restaurant(
          id: '${element['type'] ?? 'element'}/${id ?? name}',
          name: name.trim(),
          amenity: amenity.trim(),
          latitude: latitude,
          longitude: longitude,
          distanceMeters: _distanceMeters(
            originLatitude,
            originLongitude,
            latitude,
            longitude,
          ),
          cuisine: _optionalString(tags['cuisine']),
          address: _address(tags),
        ),
      );
    }

    results.sort((a, b) => a.distanceMeters.compareTo(b.distanceMeters));
    return results.take(limit).toList(growable: false);
  }

  static double? _coordinate(
    Map<String, dynamic> element,
    String directKey,
    String centerKey,
  ) {
    final direct = element[directKey];
    if (direct is num && direct.isFinite) return direct.toDouble();
    final center = element[centerKey];
    if (center is Map<String, dynamic>) {
      final value = center[directKey];
      if (value is num && value.isFinite) return value.toDouble();
    }
    return null;
  }

  static String? _optionalString(Object? value) =>
      value is String && value.trim().isNotEmpty ? value.trim() : null;

  static String? _address(Map<String, dynamic> tags) {
    final parts = <String>[];
    final street = _optionalString(tags['addr:street']);
    if (street != null) {
      final number = _optionalString(tags['addr:housenumber']);
      parts.add(number == null ? street : '$number $street');
    }
    final city = _optionalString(tags['addr:city']);
    if (city != null) parts.add(city);
    if (parts.isEmpty) return _optionalString(tags['addr:full']);
    return parts.join(', ');
  }

  static String _buildQuery({
    required double latitude,
    required double longitude,
    required double radiusMeters,
    required int limit,
  }) {
    final radius = radiusMeters.round();
    final lat = latitude.toStringAsFixed(6);
    final lon = longitude.toStringAsFixed(6);
    return '''
[out:json][timeout:20];
(
  node["amenity"~"^(restaurant|fast_food|cafe)\$"]["name"](around:$radius,$lat,$lon);
  way["amenity"~"^(restaurant|fast_food|cafe)\$"]["name"](around:$radius,$lat,$lon);
  relation["amenity"~"^(restaurant|fast_food|cafe)\$"]["name"](around:$radius,$lat,$lon);
);
out center $limit;
''';
  }

  static double _distanceMeters(
    double fromLatitude,
    double fromLongitude,
    double toLatitude,
    double toLongitude,
  ) {
    const earthRadiusMeters = 6371000.0;
    final deltaLatitude = _radians(toLatitude - fromLatitude);
    final deltaLongitude = _radians(toLongitude - fromLongitude);
    final a =
        math.sin(deltaLatitude / 2) * math.sin(deltaLatitude / 2) +
        math.cos(_radians(fromLatitude)) *
            math.cos(_radians(toLatitude)) *
            math.sin(deltaLongitude / 2) *
            math.sin(deltaLongitude / 2);
    final clamped = a.clamp(0.0, 1.0);
    return earthRadiusMeters *
        2 *
        math.atan2(math.sqrt(clamped), math.sqrt(1 - clamped));
  }

  static double _radians(double degrees) => degrees * math.pi / 180;

  void close() {
    if (_ownsClient) _client.close();
  }
}
