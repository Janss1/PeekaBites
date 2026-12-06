class Restaurant {
  const Restaurant({
    required this.id,
    required this.name,
    required this.amenity,
    required this.latitude,
    required this.longitude,
    required this.distanceMeters,
    this.cuisine,
    this.address,
  });

  final String id;
  final String name;
  final String amenity;
  final double latitude;
  final double longitude;
  final double distanceMeters;
  final String? cuisine;
  final String? address;

  String get categoryLabel => switch (amenity) {
    'cafe' => 'Café',
    'fast_food' => 'Fast food',
    _ => 'Restaurant',
  };
}
