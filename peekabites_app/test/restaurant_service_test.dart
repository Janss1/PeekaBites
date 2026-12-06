import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:peekabites_app/data/restaurant_service.dart';

const _endpoint = 'https://example.test/overpass';

String _payload() => jsonEncode({
  'elements': [
    {
      'type': 'node',
      'id': 2,
      'lat': 52.5210,
      'lon': 13.4060,
      'tags': {
        'amenity': 'cafe',
        'name': 'Far Cafe',
        'cuisine': 'coffee_shop',
        'addr:street': 'Main Street',
        'addr:housenumber': '5',
        'addr:city': 'Berlin',
      },
    },
    {
      'type': 'way',
      'id': 1,
      'center': {'lat': 52.5201, 'lon': 13.4051},
      'tags': {
        'amenity': 'restaurant',
        'name': 'Near Restaurant',
        'cuisine': 'italian',
      },
    },
    {
      'type': 'node',
      'id': 3,
      'lat': 52.5200,
      'lon': 13.4050,
      'tags': {'amenity': 'restaurant'},
    },
  ],
});

void main() {
  test('parses, sorts, and limits nearby restaurants', () async {
    final client = MockClient((request) async {
      expect(request.url.queryParameters['data'], contains('around:3000'));
      expect(request.headers['User-Agent'], contains('PeekaBites'));
      return http.Response(_payload(), 200);
    });
    final service = OverpassRestaurantService(
      client: client,
      endpoints: [Uri.parse(_endpoint)],
    );

    final results = await service.findNearby(
      latitude: 52.52,
      longitude: 13.405,
      radiusMeters: 3000,
      limit: 10,
    );

    expect(results, hasLength(2));
    expect(results.first.name, 'Near Restaurant');
    expect(results.first.categoryLabel, 'Restaurant');
    expect(results.first.cuisine, 'italian');
    expect(results.first.address, isNull);
    expect(results.last.name, 'Far Cafe');
    expect(results.last.categoryLabel, 'Café');
    expect(results.last.address, '5 Main Street, Berlin');
    expect(results.first.distanceMeters, lessThan(results.last.distanceMeters));
  });

  test('falls back to a second Overpass endpoint', () async {
    final client = MockClient((request) async {
      if (request.url.host == 'primary.test') {
        return http.Response('busy', 502);
      }
      return http.Response(_payload(), 200);
    });
    final service = OverpassRestaurantService(
      client: client,
      endpoints: [
        Uri.parse('https://primary.test/overpass'),
        Uri.parse('https://fallback.test/overpass'),
      ],
    );

    final results = await service.findNearby(
      latitude: 52.52,
      longitude: 13.405,
    );

    expect(results, hasLength(2));
  });

  test('reports rate limiting when every endpoint is busy', () async {
    final client = MockClient(
      (request) async => http.Response('rate limited', 429),
    );
    final service = OverpassRestaurantService(
      client: client,
      endpoints: [Uri.parse(_endpoint)],
    );

    await expectLater(
      service.findNearby(latitude: 52.52, longitude: 13.405),
      throwsA(
        isA<RestaurantServiceException>().having(
          (error) => error.kind,
          'kind',
          RestaurantServiceError.rateLimited,
        ),
      ),
    );
  });

  test('reports invalid responses', () async {
    final client = MockClient(
      (request) async => http.Response('not json', 200),
    );
    final service = OverpassRestaurantService(
      client: client,
      endpoints: [Uri.parse(_endpoint)],
    );

    await expectLater(
      service.findNearby(latitude: 52.52, longitude: 13.405),
      throwsA(
        isA<RestaurantServiceException>().having(
          (error) => error.kind,
          'kind',
          RestaurantServiceError.invalidResponse,
        ),
      ),
    );
  });

  test('reports network failures', () async {
    final client = MockClient(
      (request) async => throw http.ClientException('offline'),
    );
    final service = OverpassRestaurantService(
      client: client,
      endpoints: [Uri.parse(_endpoint)],
    );

    await expectLater(
      service.findNearby(latitude: 52.52, longitude: 13.405),
      throwsA(
        isA<RestaurantServiceException>().having(
          (error) => error.kind,
          'kind',
          RestaurantServiceError.network,
        ),
      ),
    );
  });

  test('returns an empty list when no named restaurants are found', () async {
    final client = MockClient(
      (request) async => http.Response('{"elements": []}', 200),
    );
    final service = OverpassRestaurantService(
      client: client,
      endpoints: [Uri.parse(_endpoint)],
    );

    expect(
      await service.findNearby(latitude: 52.52, longitude: 13.405),
      isEmpty,
    );
  });

  test('validates coordinates, radius, and limit', () {
    final service = OverpassRestaurantService(
      client: MockClient((request) async => http.Response('{}', 200)),
      endpoints: [Uri.parse(_endpoint)],
    );

    expect(
      () => service.findNearby(latitude: 100, longitude: 13.405),
      throwsArgumentError,
    );
    expect(
      () => service.findNearby(
        latitude: 52.52,
        longitude: 13.405,
        radiusMeters: 50,
      ),
      throwsArgumentError,
    );
    expect(
      () => service.findNearby(latitude: 52.52, longitude: 13.405, limit: 0),
      throwsArgumentError,
    );
  });
}
