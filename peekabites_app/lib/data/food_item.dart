enum NutritionSource { aiEstimate, userEntered, userCorrected }

class FoodItem {
  const FoodItem({
    required this.name,
    required this.servingAmount,
    required this.servingUnit,
    required this.servings,
    required this.caloriesPerServing,
    required this.proteinPerServing,
    required this.carbohydratesPerServing,
    required this.fatPerServing,
    required this.nutritionSource,
  });

  final String name;
  final double servingAmount;
  final String servingUnit;
  final double servings;
  final double caloriesPerServing;
  final double proteinPerServing;
  final double carbohydratesPerServing;
  final double fatPerServing;
  final NutritionSource nutritionSource;

  double get calories => caloriesPerServing * servings;
  double get protein => proteinPerServing * servings;
  double get carbohydrates => carbohydratesPerServing * servings;
  double get fat => fatPerServing * servings;

  FoodItem copyWith({
    String? name,
    double? servings,
    double? servingAmount,
    double? caloriesPerServing,
    double? proteinPerServing,
    double? carbohydratesPerServing,
    double? fatPerServing,
    NutritionSource? nutritionSource,
  }) {
    return FoodItem(
      name: name ?? this.name,
      servingAmount: servingAmount ?? this.servingAmount,
      servingUnit: servingUnit,
      servings: servings ?? this.servings,
      caloriesPerServing: caloriesPerServing ?? this.caloriesPerServing,
      proteinPerServing: proteinPerServing ?? this.proteinPerServing,
      carbohydratesPerServing:
          carbohydratesPerServing ?? this.carbohydratesPerServing,
      fatPerServing: fatPerServing ?? this.fatPerServing,
      nutritionSource: nutritionSource ?? this.nutritionSource,
    );
  }

  Map<String, Object> toFirestore() => {
    'name': name.trim(),
    'servingAmount': servingAmount,
    'servingUnit': servingUnit,
    'servings': servings,
    'calories': calories,
    'protein': protein,
    'carbohydrates': carbohydrates,
    'fat': fat,
    'nutritionSource': switch (nutritionSource) {
      NutritionSource.aiEstimate => 'ai_estimate',
      NutritionSource.userEntered => 'user_entered',
      NutritionSource.userCorrected => 'user_corrected',
    },
  };

  static FoodItem fromAnalysis(Map<dynamic, dynamic> value) {
    final name = value['name'];
    final servingAmount = _number(value['servingAmount'], 'servingAmount');
    final servingUnit = value['servingUnit'];
    if (name is! String || name.trim().isEmpty || servingUnit is! String) {
      throw const FormatException('Food name or serving unit is invalid.');
    }

    return FoodItem(
      name: name.trim(),
      servingAmount: _positive(servingAmount, 'servingAmount'),
      servingUnit: servingUnit.trim().isEmpty ? 'serving' : servingUnit.trim(),
      servings: 1,
      caloriesPerServing: _nonNegative(
        _number(value['calories'], 'calories'),
        'calories',
      ),
      proteinPerServing: _nonNegative(
        _number(value['protein'], 'protein'),
        'protein',
      ),
      carbohydratesPerServing: _nonNegative(
        _number(value['carbohydrates'], 'carbohydrates'),
        'carbohydrates',
      ),
      fatPerServing: _nonNegative(_number(value['fat'], 'fat'), 'fat'),
      nutritionSource: NutritionSource.aiEstimate,
    );
  }

  static double _number(Object? value, String field) {
    if (value is num && value.isFinite) return value.toDouble();
    throw FormatException('Invalid numeric value for $field.');
  }

  static double _positive(double value, String field) {
    if (value > 0) return value;
    throw FormatException('$field must be greater than zero.');
  }

  static double _nonNegative(double value, String field) {
    if (value >= 0) return value;
    throw FormatException('$field cannot be negative.');
  }
}
