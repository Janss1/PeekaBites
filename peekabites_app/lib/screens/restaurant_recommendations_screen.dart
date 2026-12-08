import 'package:material_ui/material_ui.dart';

import '../data/location_service.dart';
import '../data/map_launcher.dart';
import '../data/restaurant.dart';
import '../data/restaurant_service.dart';
import '../theme/app_theme.dart';
import '../widgets/pb_widgets.dart';

class RestaurantRecommendationsScreen extends StatefulWidget {
  const RestaurantRecommendationsScreen({
    super.key,
    this.restaurantService,
    this.locationService,
    this.mapLauncher,
    this.embedded = false,
  });

  final RestaurantService? restaurantService;
  final LocationService? locationService;
  final MapLauncher? mapLauncher;
  final bool embedded;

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
  late final MapLauncher _mapLauncher =
      widget.mapLauncher ?? const UrlMapLauncher();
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

  Future<void> _openInMaps(Restaurant restaurant) async {
    final opened = await _mapLauncher.open(
      latitude: restaurant.latitude,
      longitude: restaurant.longitude,
      label: restaurant.name,
    );
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No map app could open for this restaurant.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final content = SafeArea(
      bottom: false,
      child: Column(
        children: [
          PbTopBar(
            title: 'Nearby',
            subtitle: 'Using your current location',
            showBack: !widget.embedded,
          ),
          Expanded(child: _body()),
        ],
      ),
    );
    if (widget.embedded) return content;
    return Scaffold(backgroundColor: AppColors.background, body: content);
  }

  Widget _body() {
    return PbScrollBody(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
      onRefresh: _findRestaurants,
      children: [
        PbSurface(
          color: AppColors.primarySoft,
          borderColor: AppColors.primarySoft,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.place_outlined, color: AppColors.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Find a place to eat', style: AppText.cardTitle),
                    const SizedBox(height: 4),
                    Text(
                      'Uses your approximate location to search '
                      'OpenStreetMap. Your location is not stored by '
                      'PeekaBites.',
                      style: AppText.small,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        PbPrimaryButton(
          key: const Key('restaurant-find'),
          label: _isLoading
              ? 'Finding restaurants…'
              : 'Find restaurants near me',
          icon: Icons.my_location,
          isLoading: _isLoading,
          onPressed: _isLoading ? null : _findRestaurants,
        ),
        if (_error != null) ...[
          const SizedBox(height: 14),
          PbMessageCard(message: _error!, isError: true),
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
          const PbEmptyState(
            icon: Icons.storefront_outlined,
            title: 'No restaurants found nearby',
            message:
                'No restaurants found within 3 km. Try again later or move '
                'to a different area.',
          )
        else if (_restaurants.isNotEmpty) ...[
          Row(
            children: [
              const Expanded(
                child: Text('Places nearby', style: AppText.sectionTitle),
              ),
              Text('${_restaurants.length} found', style: AppText.small),
            ],
          ),
          const SizedBox(height: 10),
          PbSurface(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            child: Column(
              children: [
                for (var index = 0; index < _restaurants.length; index++) ...[
                  _RestaurantRow(
                    restaurant: _restaurants[index],
                    onTap: () => _openInMaps(_restaurants[index]),
                  ),
                  if (index != _restaurants.length - 1)
                    const PbDivider(indent: 12, endIndent: 12),
                ],
              ],
            ),
          ),
        ],
        const SizedBox(height: 22),
        Text(
          'Restaurant data © OpenStreetMap contributors, available under '
          'the Open Database License (ODbL). Results may be incomplete or '
          'out of date.',
          style: AppText.small,
        ),
      ],
    );
  }
}

class _RestaurantRow extends StatelessWidget {
  const _RestaurantRow({required this.restaurant, required this.onTap});

  final Restaurant restaurant;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final details = <String>[
      restaurant.categoryLabel,
      if (restaurant.cuisine != null)
        _capitalize(restaurant.cuisine!.replaceAll('_', ' ')),
      _formatDistance(restaurant.distanceMeters),
    ];
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      trailing: const Icon(
        Icons.directions_outlined,
        size: 20,
        color: AppColors.primary,
      ),
      leading: PbMealThumb(
        icon: restaurant.amenity == 'cafe'
            ? Icons.local_cafe_outlined
            : Icons.restaurant_outlined,
      ),
      title: Text(restaurant.name, style: AppText.cardTitle),
      subtitle: Text(
        [
          details.join(' · '),
          if (restaurant.address != null) restaurant.address!,
        ].join('\n'),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: AppText.small,
      ),
      isThreeLine: restaurant.address != null,
    );
  }
}

String _capitalize(String value) =>
    value.isEmpty ? value : '${value[0].toUpperCase()}${value.substring(1)}';

String _formatDistance(double meters) {
  if (meters < 1000) return '${meters.round()} m';
  return '${(meters / 1000).toStringAsFixed(1)} km';
}
