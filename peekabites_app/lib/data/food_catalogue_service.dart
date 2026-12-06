import 'package:flutter/services.dart';

import 'food_catalogue.dart';

class FoodCatalogueService {
  FoodCatalogueService({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  static const assetPath = 'assets/food_catalogue.json';

  final AssetBundle _bundle;
  Future<FoodCatalogue>? _cached;

  Future<FoodCatalogue> load() => _cached ??= _load();

  Future<FoodCatalogue> _load() async {
    final raw = await _bundle.loadString(assetPath);
    return FoodCatalogue.fromJsonString(raw);
  }
}
