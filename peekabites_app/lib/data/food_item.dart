enum NutritionSource { usda, aiEstimate, userEntered, userCorrected }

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
    this.fdcId,
    this.usdaDataType,
    this.usdaDescription,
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
  final int? fdcId;
  final String? usdaDataType;
  final String? usdaDescription;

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
    int? fdcId,
    String? usdaDataType,
    String? usdaDescription,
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
      fdcId: fdcId ?? this.fdcId,
      usdaDataType: usdaDataType ?? this.usdaDataType,
      usdaDescription: usdaDescription ?? this.usdaDescription,
    );
  }

  Map<String, Object> toFirestore() {
    final data = <String, Object>{
      'name': name.trim(),
      'servingAmount': servingAmount,
      'servingUnit': servingUnit,
      'servings': servings,
      'calories': calories,
      'protein': protein,
      'carbohydrates': carbohydrates,
      'fat': fat,
      'nutritionSource': switch (nutritionSource) {
        NutritionSource.usda => 'usda',
        NutritionSource.aiEstimate => 'ai_estimate',
        NutritionSource.userEntered => 'user_entered',
        NutritionSource.userCorrected => 'user_corrected',
      },
    };
    if (fdcId case final id?) data['fdcId'] = id;
    if (usdaDataType case final dataType?) data['usdaDataType'] = dataType;
    if (usdaDescription case final description?) {
      data['usdaDescription'] = description;
    }
    return data;
  }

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

  factory FoodItem.fromFirestore(Map<dynamic, dynamic> value) {
    final name = value['name'];
    if (name is! String || name.trim().isEmpty) {
      throw const FormatException('Saved food name is invalid.');
    }
    final rawServings = value['servings'];
    final servings = rawServings == null
        ? 1.0
        : _positive(_number(rawServings, 'servings'), 'servings');
    final source = switch (value['nutritionSource']) {
      'usda' => NutritionSource.usda,
      'ai_estimate' => NutritionSource.aiEstimate,
      'user_corrected' => NutritionSource.userCorrected,
      'user_entered' => NutritionSource.userEntered,
      _ => NutritionSource.userEntered,
    };
    final rawFdcId = value['fdcId'];
    if (rawFdcId != null &&
        (rawFdcId is! num ||
            !rawFdcId.isFinite ||
            rawFdcId < 0 ||
            rawFdcId != rawFdcId.roundToDouble())) {
      throw const FormatException('Saved USDA food ID is invalid.');
    }

    return FoodItem(
      name: name.trim(),
      servingAmount: value['servingAmount'] == null
          ? 1
          : _positive(
              _number(value['servingAmount'], 'servingAmount'),
              'servingAmount',
            ),
      servingUnit: value['servingUnit'] is String
          ? (value['servingUnit']! as String)
          : 'serving',
      servings: servings,
      caloriesPerServing: _nonNegative(
        _number(value['calories'], 'calories') / servings,
        'calories',
      ),
      proteinPerServing: _nonNegative(
        _number(value['protein'], 'protein') / servings,
        'protein',
      ),
      carbohydratesPerServing: _nonNegative(
        _number(value['carbohydrates'], 'carbohydrates') / servings,
        'carbohydrates',
      ),
      fatPerServing: _nonNegative(
        _number(value['fat'], 'fat') / servings,
        'fat',
      ),
      nutritionSource: source,
      fdcId: (rawFdcId as num?)?.toInt(),
      usdaDataType: value['usdaDataType'] is String
          ? value['usdaDataType']! as String
          : null,
      usdaDescription: value['usdaDescription'] is String
          ? value['usdaDescription']! as String
          : null,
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
