import 'package:material_ui/material_ui.dart';

import '../data/location_service.dart';
import '../data/restaurant.dart';
import '../data/restaurant_service.dart';

class RestaurantRecommendationsScreen extends StatefulWidget {
  const RestaurantRecommendationsScreen({
    super.key,
    this.restaurantService,
    this.locationService,
  });

  final RestaurantService? restaurantService;
  final LocationService? locationService;

  @override
  State<RestaurantRecommendationsScreen> createState() =>
      _RestaurantRecommendationsScreenState();
}

class _RestaurantRecommendationsScreenState
    extends State<RestaurantRecommendationsScreen> {
  late final RestaurantService _restaurantService =
      widget.restaurantService ?? OverpassRestaurantService();
  late final LocationService _locationService =
      widget.locationService ?? const GeolocatorLocationService();
  late final bool _ownsRestaurantService = widget.restaurantService == null;

  List<Restaurant> _restaurants = const <Restaurant>[];
  bool _isLoading = false;
  bool _hasSearched = false;
  bool _permissionDeniedForever = false;
  String? _error;

  @override
  void dispose() {
    if (_ownsRestaurantService) {
      final service = _restaurantService;
      if (service is OverpassRestaurantService) service.close();
    }
    super.dispose();
  }

  Future<void> _findRestaurants() async {
    if (_isLoading) return;
    setState(() {
      _isLoading = true;
      _error = null;
      _permissionDeniedForever = false;
    });
    try {
      final location = await _locationService.currentLocation();
      final restaurants = await _restaurantService.findNearby(
        latitude: location.latitude,
        longitude: location.longitude,
        radiusMeters: 3000,
        limit: 30,
      );
      if (!mounted) return;
      setState(() {
        _restaurants = restaurants;
        _hasSearched = true;
      });
    } on LocationFailure catch (error) {
      if (mounted) {
        setState(() {
          _error = error.message;
          _permissionDeniedForever =
              error.kind == LocationFailureKind.permissionDeniedForever;
        });
      }
    } on RestaurantServiceException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on Exception catch (error) {
      if (mounted) {
        setState(() => _error = 'Unable to find restaurants: $error');
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _openSettings() async {
    await _locationService.openSettings();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Nearby restaurants')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Find a place to eat',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 4),
          Text(
            'Uses your approximate location to search OpenStreetMap for '
            'restaurants, cafés, and fast food within 3 km. Your location is '
            'not stored by PeekaBites.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            key: const Key('restaurant-find'),
            onPressed: _isLoading ? null : _findRestaurants,
            icon: _isLoading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.my_location),
            label: Text(
              _isLoading ? 'Finding restaurants…' : 'Find restaurants near me',
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 14),
            _RestaurantMessage(message: _error!, isError: true),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  key: const Key('restaurant-retry'),
                  onPressed: _isLoading ? null : _findRestaurants,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Retry'),
                ),
                if (_permissionDeniedForever)
                  OutlinedButton.icon(
                    key: const Key('restaurant-open-settings'),
                    onPressed: _openSettings,
                    icon: const Icon(Icons.settings_outlined),
                    label: const Text('Open settings'),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          if (_isLoading)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_hasSearched && _restaurants.isEmpty && _error == null)
            const _RestaurantMessage(
              message:
                  'No restaurants found within 3 km. Try again later or move '
                  'to a different area.',
            )
          else
            ..._restaurants.map(
              (restaurant) => _RestaurantCard(restaurant: restaurant),
            ),
          const SizedBox(height: 20),
          Text(
            'Restaurant data © OpenStreetMap contributors, available under '
            'the Open Database License (ODbL). Results may be incomplete or '
            'out of date.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _RestaurantCard extends StatelessWidget {
  const _RestaurantCard({required this.restaurant});

  final Restaurant restaurant;

  @override
  Widget build(BuildContext context) {
    final details = <String>[
      restaurant.categoryLabel,
      if (restaurant.cuisine != null)
        _capitalize(restaurant.cuisine!.replaceAll('_', ' ')),
      _formatDistance(restaurant.distanceMeters),
    ];
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: Theme.of(context).colorScheme.secondaryContainer,
          child: Icon(
            restaurant.amenity == 'cafe'
                ? Icons.local_cafe_outlined
                : Icons.restaurant_outlined,
          ),
        ),
        title: Text(restaurant.name),
        subtitle: Text(
          [
            details.join(' · '),
            if (restaurant.address != null) restaurant.address!,
          ].join('\n'),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        isThreeLine: restaurant.address != null,
      ),
    );
  }
}

class _RestaurantMessage extends StatelessWidget {
  const _RestaurantMessage({required this.message, this.isError = false});

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: isError
          ? Theme.of(context).colorScheme.errorContainer
          : Theme.of(context).colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Text(message),
  );
}

String _capitalize(String value) =>
    value.isEmpty ? value : '${value[0].toUpperCase()}${value.substring(1)}';

String _formatDistance(double meters) {
  if (meters < 1000) return '${meters.round()} m';
  return '${(meters / 1000).toStringAsFixed(1)} km';
}
