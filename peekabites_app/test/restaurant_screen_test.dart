import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:peekabites_app/data/location_service.dart';
import 'package:peekabites_app/data/map_launcher.dart';
import 'package:peekabites_app/data/restaurant.dart';
import 'package:peekabites_app/data/restaurant_service.dart';
import 'package:peekabites_app/screens/restaurant_recommendations_screen.dart';

class _FakeLocationService implements LocationService {
  _FakeLocationService({this.failure});

  final LocationFailure? failure;
  bool openedSettings = false;

  @override
  Future<DeviceLocation> currentLocation() async {
    if (failure != null) throw failure!;
    return const DeviceLocation(latitude: 52.52, longitude: 13.405);
  }

  @override
  Future<bool> openSettings() async {
    openedSettings = true;
    return true;
  }
}

class _FakeRestaurantService implements RestaurantService {
  _FakeRestaurantService({this.restaurants = const [], this.failure});

  final List<Restaurant> restaurants;
  final RestaurantServiceException? failure;

  @override
  Future<List<Restaurant>> findNearby({
    required double latitude,
    required double longitude,
    double radiusMeters = 3000,
    int limit = 30,
  }) async {
    if (failure != null) throw failure!;
    return restaurants;
  }
}

class _FakeMapLauncher implements MapLauncher {
  _FakeMapLauncher({this.opens = true});

  final bool opens;
  double? latitude;
  double? longitude;
  String? label;

  @override
  Future<bool> open({
    required double latitude,
    required double longitude,
    required String label,
  }) async {
    this.latitude = latitude;
    this.longitude = longitude;
    this.label = label;
    return opens;
  }
}

Widget _screen({
  required LocationService locationService,
  required RestaurantService restaurantService,
  MapLauncher? mapLauncher,
}) => MaterialApp(
  home: RestaurantRecommendationsScreen(
    locationService: locationService,
    restaurantService: restaurantService,
    mapLauncher: mapLauncher,
  ),
);

void main() {
  testWidgets('finds and displays nearby restaurants with attribution', (
    tester,
  ) async {
    final locationService = _FakeLocationService();
    final restaurantService = _FakeRestaurantService(
      restaurants: const [
        Restaurant(
          id: 'node/1',
          name: 'Near Restaurant',
          amenity: 'restaurant',
          latitude: 52.5201,
          longitude: 13.4051,
          distanceMeters: 150,
          cuisine: 'italian',
          address: '5 Main Street, Berlin',
        ),
        Restaurant(
          id: 'node/2',
          name: 'Far Cafe',
          amenity: 'cafe',
          latitude: 52.521,
          longitude: 13.406,
          distanceMeters: 1200,
        ),
      ],
    );

    await tester.pumpWidget(
      _screen(
        locationService: locationService,
        restaurantService: restaurantService,
      ),
    );
    await tester.tap(find.byKey(const Key('restaurant-find')));
    await tester.pumpAndSettle();

    expect(find.text('Near Restaurant'), findsOneWidget);
    expect(find.textContaining('150 m'), findsOneWidget);
    expect(find.textContaining('1.2 km'), findsOneWidget);
    expect(find.textContaining('OpenStreetMap contributors'), findsOneWidget);
  });

  testWidgets('opens a restaurant location in the map launcher', (
    tester,
  ) async {
    final mapLauncher = _FakeMapLauncher();
    await tester.pumpWidget(
      _screen(
        locationService: _FakeLocationService(),
        restaurantService: _FakeRestaurantService(
          restaurants: const [
            Restaurant(
              id: 'node/1',
              name: 'Near Restaurant',
              amenity: 'restaurant',
              latitude: 52.5201,
              longitude: 13.4051,
              distanceMeters: 150,
            ),
          ],
        ),
        mapLauncher: mapLauncher,
      ),
    );
    await tester.tap(find.byKey(const Key('restaurant-find')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Near Restaurant'));
    await tester.pumpAndSettle();

    expect(mapLauncher.latitude, 52.5201);
    expect(mapLauncher.longitude, 13.4051);
    expect(mapLauncher.label, 'Near Restaurant');
  });

  testWidgets('tells the user when no map app can open', (tester) async {
    await tester.pumpWidget(
      _screen(
        locationService: _FakeLocationService(),
        restaurantService: _FakeRestaurantService(
          restaurants: const [
            Restaurant(
              id: 'node/1',
              name: 'Near Restaurant',
              amenity: 'restaurant',
              latitude: 52.5201,
              longitude: 13.4051,
              distanceMeters: 150,
            ),
          ],
        ),
        mapLauncher: _FakeMapLauncher(opens: false),
      ),
    );
    await tester.tap(find.byKey(const Key('restaurant-find')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Near Restaurant'));
    await tester.pumpAndSettle();

    expect(
      find.text('No map app could open for this restaurant.'),
      findsOneWidget,
    );
  });

  testWidgets('shows an empty state when no restaurants are found', (
    tester,
  ) async {
    await tester.pumpWidget(
      _screen(
        locationService: _FakeLocationService(),
        restaurantService: _FakeRestaurantService(),
      ),
    );
    await tester.tap(find.byKey(const Key('restaurant-find')));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('No restaurants found within 3 km'),
      findsOneWidget,
    );
  });

  testWidgets('explains blocked location access and opens settings', (
    tester,
  ) async {
    final locationService = _FakeLocationService(
      failure: const LocationFailure(
        LocationFailureKind.permissionDeniedForever,
        'Location access is blocked for PeekaBites.',
      ),
    );

    await tester.pumpWidget(
      _screen(
        locationService: locationService,
        restaurantService: _FakeRestaurantService(),
      ),
    );
    await tester.tap(find.byKey(const Key('restaurant-find')));
    await tester.pumpAndSettle();

    expect(find.textContaining('Location access is blocked'), findsOneWidget);
    await tester.tap(find.byKey(const Key('restaurant-open-settings')));
    await tester.pumpAndSettle();
    expect(locationService.openedSettings, isTrue);
  });

  testWidgets('shows a service error and allows retrying', (tester) async {
    await tester.pumpWidget(
      _screen(
        locationService: _FakeLocationService(),
        restaurantService: _FakeRestaurantService(
          failure: const RestaurantServiceException(
            RestaurantServiceError.rateLimited,
            'OpenStreetMap is rate-limiting requests.',
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('restaurant-find')));
    await tester.pumpAndSettle();

    expect(find.textContaining('rate-limiting'), findsOneWidget);
    expect(find.byKey(const Key('restaurant-retry')), findsOneWidget);
  });
}
