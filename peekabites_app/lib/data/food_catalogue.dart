import 'dart:convert';

import 'food_item.dart';
import 'user_profile.dart';

class CatalogueFood {
  const CatalogueFood({
    required this.name,
    required this.category,
    required this.fdcId,
    required this.dataSource,
    required this.dataType,
    required this.usdaDescription,
    required this.servingAmount,
    required this.servingUnit,
    required this.caloriesPerServing,
    required this.proteinPerServing,
    required this.carbohydratesPerServing,
    required this.fatPerServing,
    required this.dietaryTags,
    required this.allergens,
    this.imageAsset,
    this.lastReviewed,
  });

  final String name;
  final String category;
  final int fdcId;
  final String dataSource;
  final String dataType;
  final String usdaDescription;
  final double servingAmount;
  final String servingUnit;
  final double caloriesPerServing;
  final double proteinPerServing;
  final double carbohydratesPerServing;
  final double fatPerServing;
  final Set<String> dietaryTags;
  final Set<String> allergens;

  /// Optional bundled WebP image shown on recommendation cards.
  final String? imageAsset;
  final DateTime? lastReviewed;

  factory CatalogueFood.fromJson(Map<String, dynamic> json) {
    final name = json['name'];
    final category = json['category'];
    final fdcId = json['fdcId'];
    final dataSource = json['dataSource'];
    final dataType = json['dataType'];
    final usdaDescription = json['usdaDescription'];
    final servingUnit = json['servingUnit'];
    final nutrition = json['nutrition'];
    if (name is! String ||
        name.trim().isEmpty ||
        category is! String ||
        category.trim().isEmpty ||
        fdcId is! num ||
        fdcId <= 0 ||
        fdcId != fdcId.roundToDouble() ||
        dataSource is! String ||
        dataSource.trim().isEmpty ||
        dataType is! String ||
        dataType.trim().isEmpty ||
        usdaDescription is! String ||
        usdaDescription.trim().isEmpty ||
        servingUnit is! String ||
        servingUnit.trim().isEmpty ||
        nutrition is! Map<String, dynamic>) {
      throw const FormatException('Food catalogue entry is invalid.');
    }

    return CatalogueFood(
      name: name.trim(),
      category: category.trim(),
      fdcId: fdcId.toInt(),
      dataSource: dataSource.trim(),
      dataType: dataType.trim(),
      usdaDescription: usdaDescription.trim(),
      servingAmount: _positive(json['servingAmount'], 'servingAmount'),
      servingUnit: servingUnit.trim(),
      caloriesPerServing: _nonNegative(nutrition['calories'], 'calories'),
      proteinPerServing: _nonNegative(nutrition['protein'], 'protein'),
      carbohydratesPerServing: _nonNegative(
        nutrition['carbohydrates'],
        'carbohydrates',
      ),
      fatPerServing: _nonNegative(nutrition['fat'], 'fat'),
      dietaryTags: _stringSet(json['dietaryTags'], 'dietaryTags'),
      allergens: _stringSet(json['allergens'], 'allergens'),
      imageAsset:
          json['imageAsset'] is String &&
              (json['imageAsset']! as String).trim().isNotEmpty
          ? (json['imageAsset']! as String).trim()
          : null,
      lastReviewed: json['lastReviewed'] is String
          ? DateTime.tryParse(json['lastReviewed']! as String)
          : null,
    );
  }

  bool matchesDiet(DietaryPreference preference) => switch (preference) {
    DietaryPreference.none => true,
    DietaryPreference.vegan => dietaryTags.contains('vegan'),
    DietaryPreference.vegetarian =>
      dietaryTags.contains('vegetarian') || dietaryTags.contains('vegan'),
    DietaryPreference.pescatarian =>
      dietaryTags.contains('pescatarian') ||
          dietaryTags.contains('vegetarian') ||
          dietaryTags.contains('vegan'),
  };

  bool containsAnyAllergen(Set<String> selected) =>
      selected.isNotEmpty && allergens.any(selected.contains);

  double get proteinPerCalorie =>
      caloriesPerServing <= 0 ? 0 : proteinPerServing / caloriesPerServing;

  FoodItem toFoodItem({double servings = 1}) => FoodItem(
    name: name,
    servingAmount: servingAmount,
    servingUnit: servingUnit,
    servings: servings,
    caloriesPerServing: caloriesPerServing,
    proteinPerServing: proteinPerServing,
    carbohydratesPerServing: carbohydratesPerServing,
    fatPerServing: fatPerServing,
    nutritionSource: NutritionSource.usda,
    fdcId: fdcId,
    usdaDataType: dataType,
    usdaDescription: usdaDescription,
  );
}

class FoodCatalogue {
  const FoodCatalogue({
    required this.version,
    required this.source,
    required this.reviewedAt,
    required this.note,
    required this.foods,
  });

  final int version;
  final String source;
  final DateTime? reviewedAt;
  final String note;
  final List<CatalogueFood> foods;

  factory FoodCatalogue.fromJsonString(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic> || decoded['foods'] is! List) {
      throw const FormatException('Food catalogue is invalid.');
    }
    final version = decoded['version'];
    final source = decoded['source'];
    final note = decoded['note'];
    if (version is! num ||
        version != version.roundToDouble() ||
        source is! String ||
        source.trim().isEmpty ||
        note is! String) {
      throw const FormatException('Food catalogue metadata is invalid.');
    }

    final foods = <CatalogueFood>[];
    for (final entry in decoded['foods']! as List<dynamic>) {
      if (entry is! Map<String, dynamic>) {
        throw const FormatException('Food catalogue entry is invalid.');
      }
      foods.add(CatalogueFood.fromJson(entry));
    }

    return FoodCatalogue(
      version: version.toInt(),
      source: source.trim(),
      reviewedAt: decoded['reviewedAt'] is String
          ? DateTime.tryParse(decoded['reviewedAt']! as String)
          : null,
      note: note,
      foods: List<CatalogueFood>.unmodifiable(foods),
    );
  }

  /// Filters by diet and allergens, then ranks by protein per calorie.
  ///
  /// This is a general-purpose ranking, not medical or dietary advice.
  List<CatalogueFood> recommendations({
    DietaryPreference dietaryPreference = DietaryPreference.none,
    Set<String> allergens = const <String>{},
    int limit = 12,
  }) {
    if (limit <= 0) return const <CatalogueFood>[];
    final matches =
        foods
            .where(
              (food) =>
                  food.caloriesPerServing > 0 &&
                  food.matchesDiet(dietaryPreference) &&
                  !food.containsAnyAllergen(allergens),
            )
            .toList(growable: false)
          ..sort((a, b) {
            final byProtein = b.proteinPerCalorie.compareTo(
              a.proteinPerCalorie,
            );
            if (byProtein != 0) return byProtein;
            final byCalories = a.caloriesPerServing.compareTo(
              b.caloriesPerServing,
            );
            if (byCalories != 0) return byCalories;
            return a.name.compareTo(b.name);
          });
    return matches.take(limit).toList(growable: false);
  }
}

Set<String> _stringSet(Object? value, String field) {
  if (value is! List) {
    throw FormatException('Food catalogue $field is invalid.');
  }
  final values = <String>{};
  for (final entry in value) {
    if (entry is! String || entry.trim().isEmpty) {
      throw FormatException('Food catalogue $field is invalid.');
    }
    values.add(entry.trim());
  }
  return Set<String>.unmodifiable(values);
}

double _positive(Object? value, String field) {
  final number = _number(value, field);
  if (number <= 0) {
    throw FormatException('Food catalogue $field must be greater than zero.');
  }
  return number;
}

double _nonNegative(Object? value, String field) {
  final number = _number(value, field);
  if (number < 0) {
    throw FormatException('Food catalogue $field cannot be negative.');
  }
  return number;
}

double _number(Object? value, String field) {
  if (value is num && value.isFinite) return value.toDouble();
  throw FormatException('Food catalogue $field is invalid.');
}
