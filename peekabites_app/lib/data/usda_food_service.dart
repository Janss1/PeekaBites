import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'usda_food.dart';

enum UsdaFoodServiceError {
  invalidQuery,
  rateLimited,
  unauthorized,
  notFound,
  network,
  timeout,
  http,
  invalidResponse,
}

class UsdaFoodServiceException implements Exception {
  const UsdaFoodServiceException(this.kind, this.message);

  final UsdaFoodServiceError kind;
  final String message;

  @override
  String toString() => message;
}

class UsdaFoodService {
  UsdaFoodService({http.Client? client, String? apiKey})
    : _client = client ?? http.Client(),
      _ownsClient = client == null,
      _apiKey = apiKey ?? defaultApiKey;

  /// USDA FoodData Central API key.
  ///
  /// Override at build time with
  /// `--dart-define=USDA_API_KEY=<your-key>` without editing source. The
  /// built-in key is a personal FoodData Central key for this app.
  static const defaultApiKey = String.fromEnvironment(
    'USDA_API_KEY',
    defaultValue: 'b8CGrFh7PdMRPwg6JrTQDKJBtKcccDNPWqnKWBbp',
  );

  static const _baseUrl = 'https://api.nal.usda.gov/fdc/v1';
  static const searchResultLimit = 30;
  static const _requestTimeout = Duration(seconds: 15);
  static const _dataTypes = [
    'Foundation',
    'SR Legacy',
    'Survey (FNDDS)',
    'Branded',
  ];

  final http.Client _client;
  final bool _ownsClient;
  final String _apiKey;
  final Map<String, Future<List<UsdaFoodSearchResult>>> _searchRequests = {};
  final Map<int, Future<UsdaFoodDetails>> _detailRequests = {};

  Future<List<UsdaFoodSearchResult>> searchFoods(String query) {
    final normalizedQuery = query.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (normalizedQuery.isEmpty) {
      throw const UsdaFoodServiceException(
        UsdaFoodServiceError.invalidQuery,
        'Enter a food name to search.',
      );
    }

    final cacheKey = normalizedQuery.toLowerCase();
    final existing = _searchRequests[cacheKey];
    if (existing != null) return existing;

    final request = _search(normalizedQuery);
    _searchRequests[cacheKey] = request;
    return request.catchError((Object error) {
      _searchRequests.remove(cacheKey);
      throw error;
    });
  }

  Future<UsdaFoodDetails> getFoodDetails(int fdcId) {
    if (fdcId <= 0) {
      throw const UsdaFoodServiceException(
        UsdaFoodServiceError.invalidQuery,
        'The selected USDA food ID is invalid.',
      );
    }

    final existing = _detailRequests[fdcId];
    if (existing != null) return existing;

    final request = _getFoodDetails(fdcId);
    _detailRequests[fdcId] = request;
    return request.catchError((Object error) {
      _detailRequests.remove(fdcId);
      throw error;
    });
  }

  Future<List<UsdaFoodSearchResult>> _search(String query) async {
    final uri = Uri.parse('$_baseUrl/foods/search')
        .replace(queryParameters: {'api_key': _apiKey});
    final response = await _send(
      () => _client
          .post(
            uri,
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({
              'query': query,
              'pageSize': searchResultLimit,
              'pageNumber': 1,
              'dataType': _dataTypes,
            }),
          )
          .timeout(_requestTimeout),
    );
    if (response.statusCode == 401 || response.statusCode == 403) {
      throw const UsdaFoodServiceException(
        UsdaFoodServiceError.unauthorized,
        'USDA rejected the API key. Check USDA_API_KEY and try again.',
      );
    }
    if (response.statusCode == 429) {
      throw const UsdaFoodServiceException(
        UsdaFoodServiceError.rateLimited,
        'USDA search is temporarily rate-limited. Please wait and try again.',
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw UsdaFoodServiceException(
        UsdaFoodServiceError.http,
        'USDA food search failed (HTTP ${response.statusCode}).',
      );
    }

    try {
      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic> || decoded['foods'] is! List) {
        throw const FormatException('Search response has no foods list.');
      }
      final foods = decoded['foods']! as List<dynamic>;
      return foods
          .whereType<Map<String, dynamic>>()
          .map(UsdaFoodSearchResult.fromJson)
          .take(searchResultLimit)
          .toList(growable: false);
    } on FormatException {
      throw const UsdaFoodServiceException(
        UsdaFoodServiceError.invalidResponse,
        'USDA returned an invalid food search response.',
      );
    }
  }

  Future<UsdaFoodDetails> _getFoodDetails(int fdcId) async {
    final uri = Uri.parse('$_baseUrl/food/$fdcId')
        .replace(queryParameters: {'api_key': _apiKey});
    final response = await _send(
      () => _client.get(uri).timeout(_requestTimeout),
    );
    if (response.statusCode == 401 || response.statusCode == 403) {
      throw const UsdaFoodServiceException(
        UsdaFoodServiceError.unauthorized,
        'USDA rejected the API key. Check USDA_API_KEY and try again.',
      );
    }
    if (response.statusCode == 404) {
      throw const UsdaFoodServiceException(
        UsdaFoodServiceError.notFound,
        'This food record is no longer available from USDA.',
      );
    }
    if (response.statusCode == 429) {
      throw const UsdaFoodServiceException(
        UsdaFoodServiceError.rateLimited,
        'USDA is temporarily rate-limited. Please wait and try again.',
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw UsdaFoodServiceException(
        UsdaFoodServiceError.http,
        'USDA food details failed (HTTP ${response.statusCode}).',
      );
    }

    try {
      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Food details response is not an object.');
      }
      return UsdaFoodDetails.fromJson(decoded);
    } on FormatException {
      throw const UsdaFoodServiceException(
        UsdaFoodServiceError.invalidResponse,
        'USDA returned invalid food details.',
      );
    }
  }

  Future<http.Response> _send(Future<http.Response> Function() request) async {
    try {
      return await request();
    } on TimeoutException {
      throw const UsdaFoodServiceException(
        UsdaFoodServiceError.timeout,
        'USDA did not respond in time. Check your connection and retry.',
      );
    } on SocketException {
      throw const UsdaFoodServiceException(
        UsdaFoodServiceError.network,
        'Could not reach USDA. Check your internet connection and retry.',
      );
    } on http.ClientException {
      throw const UsdaFoodServiceException(
        UsdaFoodServiceError.network,
        'Could not reach USDA. Check your internet connection and retry.',
      );
    }
  }

  void close() {
    if (_ownsClient) _client.close();
  }
}
