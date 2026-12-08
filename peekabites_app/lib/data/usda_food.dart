import 'food_item.dart';

class UsdaFoodSearchResult {
  const UsdaFoodSearchResult({
    required this.fdcId,
    required this.description,
    required this.dataType,
    this.brandName,
    this.brandOwner,
    this.servingSize,
    this.servingSizeUnit,
  });

  final int fdcId;
  final String description;
  final String dataType;
  final String? brandName;
  final String? brandOwner;
  final double? servingSize;
  final String? servingSizeUnit;

  factory UsdaFoodSearchResult.fromJson(Map<String, dynamic> json) {
    final fdcId = _integer(json['fdcId'], 'fdcId');
    final description = json['description'];
    final dataType = json['dataType'];
    if (fdcId <= 0 ||
        description is! String ||
        description.trim().isEmpty ||
        dataType is! String ||
        dataType.trim().isEmpty) {
      throw const FormatException('USDA food search result is invalid.');
    }

    return UsdaFoodSearchResult(
      fdcId: fdcId,
      description: description.trim(),
      dataType: dataType.trim(),
      brandName: _optionalString(json['brandName']),
      brandOwner: _optionalString(json['brandOwner']),
      servingSize: _optionalPositiveNumber(json['servingSize']),
      servingSizeUnit: _optionalString(json['servingSizeUnit']),
    );
  }
}

class UsdaNutrient {
  const UsdaNutrient({
    required this.id,
    required this.amount,
    required this.unit,
  });

  final int id;
  final double? amount;
  final String? unit;

  factory UsdaNutrient.fromJson(Map<String, dynamic> json) {
    final rawNutrient = json['nutrient'];
    if (rawNutrient is! Map<String, dynamic>) {
      throw const FormatException('USDA nutrient identity is invalid.');
    }
    return UsdaNutrient(
      id: _integer(rawNutrient['id'], 'nutrient.id'),
      amount: _optionalFiniteNumber(json['amount']),
      unit: _optionalString(rawNutrient['unitName']),
    );
  }

  double? get normalizedAmount {
    final value = amount;
    if (value == null || value < 0) return null;

    final normalizedUnit = unit?.trim().toLowerCase();
    return switch (id) {
      1008 => switch (normalizedUnit) {
        'kcal' || 'calorie' || 'calories' => value,
        'kj' || 'kilojoule' || 'kilojoules' => value / 4.184,
        _ => null,
      },
      1003 || 1004 || 1005 => switch (normalizedUnit) {
        'g' || 'gram' || 'grams' => value,
        'mg' || 'milligram' || 'milligrams' => value / 1000,
        _ => null,
      },
      _ => null,
    };
  }
}

class UsdaNutrition {
  const UsdaNutrition({
    required this.calories,
    required this.protein,
    required this.carbohydrates,
    required this.fat,
  });

  final double? calories;
  final double? protein;
  final double? carbohydrates;
  final double? fat;

  bool get isComplete =>
      calories != null &&
      protein != null &&
      carbohydrates != null &&
      fat != null;

  static UsdaNutrition fromPer100Grams(Iterable<UsdaNutrient> nutrients) {
    final values = <int, double>{};
    for (final nutrient in nutrients) {
      if (_requiredNutrientIds.contains(nutrient.id)) {
        final value = nutrient.normalizedAmount;
        if (value != null) values.putIfAbsent(nutrient.id, () => value);
      }
    }
    return UsdaNutrition(
      calories: values[1008],
      protein: values[1003],
      carbohydrates: values[1005],
      fat: values[1004],
    );
  }

  static UsdaNutrition fromLabelNutrients(Map<String, dynamic> json) =>
      UsdaNutrition(
        calories: _labelValue(json['calories']),
        protein: _labelValue(json['protein']),
        carbohydrates: _labelValue(json['carbohydrates']),
        fat: _labelValue(json['fat']),
      );

  UsdaNutrition scale(double factor) => UsdaNutrition(
    calories: calories == null ? null : calories! * factor,
    protein: protein == null ? null : protein! * factor,
    carbohydrates: carbohydrates == null ? null : carbohydrates! * factor,
    fat: fat == null ? null : fat! * factor,
  );

  static double? _labelValue(Object? value) {
    if (value is! Map<String, dynamic>) return null;
    final amount = _optionalFiniteNumber(value['value']);
    if (amount == null || amount < 0) return null;
    return amount;
  }
}

enum UsdaNutritionBasis { brandedLabelServing, per100Grams, foodPortion }

class UsdaFoodDetails {
  const UsdaFoodDetails({
    required this.fdcId,
    required this.description,
    required this.dataType,
    required this.servingAmount,
    required this.servingUnit,
    required this.nutrition,
    required this.nutritionBasis,
    this.brandName,
    this.brandOwner,
  });

  final int fdcId;
  final String description;
  final String dataType;
  final String? brandName;
  final String? brandOwner;
  final double servingAmount;
  final String servingUnit;
  final UsdaNutrition nutrition;
  final UsdaNutritionBasis nutritionBasis;

  bool get hasCompleteNutrition => nutrition.isComplete;

  factory UsdaFoodDetails.fromJson(Map<String, dynamic> json) {
    final result = UsdaFoodSearchResult.fromJson(json);
    final nutrients = _parseNutrients(json['foodNutrients']);
    final per100Grams = UsdaNutrition.fromPer100Grams(nutrients);
    final isBranded = result.dataType.toLowerCase() == 'branded';

    if (isBranded) {
      final labelValues = json['labelNutrients'] is Map<String, dynamic>
          ? UsdaNutrition.fromLabelNutrients(
              json['labelNutrients']! as Map<String, dynamic>,
            )
          : const UsdaNutrition(
              calories: null,
              protein: null,
              carbohydrates: null,
              fat: null,
            );
      final servingSize = result.servingSize;
      final servingUnit = result.servingSizeUnit?.trim();
      final isGramServing =
          servingSize != null &&
          servingUnit != null &&
          _isGramUnit(servingUnit);
      final scaleFrom100g = isGramServing ? servingSize / 100 : null;
      final nutrition = _fillMissing(
        labelValues,
        scaleFrom100g == null
            ? const UsdaNutrition(
                calories: null,
                protein: null,
                carbohydrates: null,
                fat: null,
              )
            : per100Grams.scale(scaleFrom100g),
      );
      final hasLabelValue =
          labelValues.calories != null ||
          labelValues.protein != null ||
          labelValues.carbohydrates != null ||
          labelValues.fat != null;

      return UsdaFoodDetails(
        fdcId: result.fdcId,
        description: result.description,
        dataType: result.dataType,
        brandName: result.brandName,
        brandOwner: result.brandOwner,
        servingAmount: servingSize ?? 100,
        servingUnit: servingSize == null
            ? 'g'
            : (servingUnit?.isNotEmpty == true ? servingUnit! : 'serving'),
        nutrition: nutrition,
        nutritionBasis: hasLabelValue && servingSize != null
            ? UsdaNutritionBasis.brandedLabelServing
            : UsdaNutritionBasis.per100Grams,
      );
    }

    final portionGramWeight = _firstPortionGramWeight(json['foodPortions']);
    final servingAmount = portionGramWeight ?? 100;
    return UsdaFoodDetails(
      fdcId: result.fdcId,
      description: result.description,
      dataType: result.dataType,
      brandName: result.brandName,
      brandOwner: result.brandOwner,
      servingAmount: servingAmount,
      servingUnit: 'g',
      nutrition: per100Grams.scale(servingAmount / 100),
      nutritionBasis: portionGramWeight == null
          ? UsdaNutritionBasis.per100Grams
          : UsdaNutritionBasis.foodPortion,
    );
  }

  FoodItem toFoodItem({
    String? name,
    double? caloriesPerServing,
    double? proteinPerServing,
    double? carbohydratesPerServing,
    double? fatPerServing,
    bool userSuppliedMissingNutrition = false,
  }) {
    final calories = caloriesPerServing ?? nutrition.calories;
    final protein = proteinPerServing ?? nutrition.protein;
    final carbohydrates = carbohydratesPerServing ?? nutrition.carbohydrates;
    final fat = fatPerServing ?? nutrition.fat;
    if (calories == null ||
        protein == null ||
        carbohydrates == null ||
        fat == null) {
      throw StateError('Required USDA nutrition values are unavailable.');
    }
    return FoodItem(
      name: name?.trim().isNotEmpty == true ? name!.trim() : description,
      servingAmount: servingAmount,
      servingUnit: servingUnit,
      servings: 1,
      caloriesPerServing: calories,
      proteinPerServing: protein,
      carbohydratesPerServing: carbohydrates,
      fatPerServing: fat,
      nutritionSource: userSuppliedMissingNutrition
          ? NutritionSource.userCorrected
          : NutritionSource.usda,
      fdcId: fdcId,
      usdaDataType: dataType,
      usdaDescription: description,
    );
  }
}

const _requiredNutrientIds = {1008, 1003, 1004, 1005};

List<UsdaNutrient> _parseNutrients(Object? value) {
  if (value is! List) return const [];
  final nutrients = <UsdaNutrient>[];
  for (final entry in value) {
    if (entry is! Map<String, dynamic>) continue;
    try {
      nutrients.add(UsdaNutrient.fromJson(entry));
    } on FormatException {
      continue;
    }
  }
  return nutrients;
}

double? _firstPortionGramWeight(Object? value) {
  if (value is! List) return null;
  for (final portion in value) {
    if (portion is! Map<String, dynamic>) continue;
    final weight = _optionalPositiveNumber(portion['gramWeight']);
    if (weight != null) return weight;
  }
  return null;
}

UsdaNutrition _fillMissing(UsdaNutrition preferred, UsdaNutrition fallback) =>
    UsdaNutrition(
      calories: preferred.calories ?? fallback.calories,
      protein: preferred.protein ?? fallback.protein,
      carbohydrates: preferred.carbohydrates ?? fallback.carbohydrates,
      fat: preferred.fat ?? fallback.fat,
    );

bool _isGramUnit(String value) {
  final unit = value.toLowerCase().trim();
  return unit == 'g' || unit == 'gram' || unit == 'grams';
}

String? _optionalString(Object? value) =>
    value is String && value.trim().isNotEmpty ? value.trim() : null;

double? _optionalFiniteNumber(Object? value) {
  if (value is! num || !value.isFinite) return null;
  return value.toDouble();
}

double? _optionalPositiveNumber(Object? value) {
  final number = _optionalFiniteNumber(value);
  return number != null && number > 0 ? number : null;
}

int _integer(Object? value, String field) {
  if (value is num &&
      value.isFinite &&
      value >= 0 &&
      value == value.roundToDouble()) {
    return value.toInt();
  }
  throw FormatException('Invalid USDA $field.');
}
