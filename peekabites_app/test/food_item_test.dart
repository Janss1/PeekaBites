import 'package:flutter_test/flutter_test.dart';
import 'package:peekabites_app/data/food_item.dart';

Map<String, Object> _analysis({
  String name = 'Grilled chicken',
  num servingAmount = 120,
  String servingUnit = 'g',
  num calories = 198,
  num protein = 37,
  num carbohydrates = 0,
  num fat = 4.3,
}) => {
  'name': name,
  'servingAmount': servingAmount,
  'servingUnit': servingUnit,
  'calories': calories,
  'protein': protein,
  'carbohydrates': carbohydrates,
  'fat': fat,
};

void main() {
  test('parses a structured food estimate and marks it as an AI estimate', () {
    final item = FoodItem.fromAnalysis(_analysis());

    expect(item.name, 'Grilled chicken');
    expect(item.nutritionSource, NutritionSource.aiEstimate);
    expect(item.servingAmount, 120);
    expect(item.servingUnit, 'g');
    expect(item.servings, 1);
  });

  test('scales nutrition proportionally with serving quantity', () {
    final item = FoodItem.fromAnalysis(
      _analysis(
        name: 'Rice',
        servingAmount: 150,
        calories: 200,
        protein: 4,
        carbohydrates: 44,
        fat: 0.5,
      ),
    ).copyWith(servings: 1.5);

    expect(item.calories, 300);
    expect(item.protein, 6);
    expect(item.carbohydrates, 66);
    expect(item.fat, 0.75);
  });

  test('saves corrected per-serving values as user-corrected', () {
    final item =
        FoodItem.fromAnalysis(
          _analysis(
            name: 'Rice',
            servingAmount: 150,
            calories: 200,
            protein: 4,
            carbohydrates: 44,
            fat: 0.5,
          ),
        ).copyWith(
          caloriesPerServing: 185,
          proteinPerServing: 3.8,
          nutritionSource: NutritionSource.userCorrected,
        );

    expect(item.caloriesPerServing, 185);
    expect(item.proteinPerServing, 3.8);
    expect(item.toFirestore()['nutritionSource'], 'user_corrected');
  });

  test('rejects invalid structured food estimates', () {
    expect(
      () => FoodItem.fromAnalysis({'name': 'Soup'}),
      throwsFormatException,
    );
    expect(
      () => FoodItem.fromAnalysis(_analysis(name: '   ')),
      throwsFormatException,
    );
    expect(
      () => FoodItem.fromAnalysis(_analysis(calories: -1)),
      throwsFormatException,
    );
  });
}
