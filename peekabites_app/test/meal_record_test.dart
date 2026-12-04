import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:peekabites_app/data/food_item.dart';
import 'package:peekabites_app/data/meal_record.dart';
import 'package:peekabites_app/data/meal_repository.dart';

FoodItem _food({
  required String name,
  double servings = 1,
  double calories = 100,
  double protein = 10,
  double carbohydrates = 20,
  double fat = 5,
}) {
  return FoodItem(
    name: name,
    servingAmount: 1,
    servingUnit: 'serving',
    servings: servings,
    caloriesPerServing: calories,
    proteinPerServing: protein,
    carbohydratesPerServing: carbohydrates,
    fatPerServing: fat,
    nutritionSource: NutritionSource.userEntered,
  );
}

void main() {
  group('MealRecord', () {
    test('retains document ID, complete food items, and existing totals', () {
      final timestamp = Timestamp.fromDate(DateTime.utc(2026, 12, 4, 8));
      final record = MealRecord.fromMap({
        'userId': 'user-1',
        'category': 'lunch',
        'items': [
          {
            'name': 'Rice',
            'servingAmount': 1,
            'servingUnit': 'serving',
            'servings': 2,
            'calories': 300,
            'protein': 8,
            'carbohydrates': 64,
            'fat': 2,
            'nutritionSource': 'user_entered',
          },
        ],
        'calories': 300,
        'protein': 8,
        'carbohydrates': 64,
        'fat': 2,
        'createdAt': timestamp,
      }, mealId: 'meal-123');

      expect(record.mealId, 'meal-123');
      expect(record.category, 'lunch');
      expect(record.foodNames, ['Rice']);
      expect(record.items, hasLength(1));
      expect(record.items.single.name, 'Rice');
      expect(record.items.single.servings, 2);
      expect(record.calories, 300);
      expect(
        record.createdAt?.millisecondsSinceEpoch,
        timestamp.toDate().millisecondsSinceEpoch,
      );
    });

    test('deserializes older records without USDA metadata', () {
      final record = MealRecord.fromMap({
        'category': 'snack',
        'items': [
          {
            'name': 'Old saved food',
            'servings': 2,
            'calories': 300,
            'protein': 12,
            'carbohydrates': 40,
            'fat': 8,
          },
        ],
        'calories': 300,
        'protein': 12,
        'carbohydrates': 40,
        'fat': 8,
        'createdAt': null,
      });

      expect(record.mealId, isNull);
      expect(record.createdAt, isNull);
      expect(record.items.single.nutritionSource, NutritionSource.userEntered);
      expect(record.items.single.fdcId, isNull);
      expect(record.items.single.caloriesPerServing, 150);
      expect(record.items.single.proteinPerServing, 6);
    });
  });

  group('MealRepository foundation', () {
    test('recalculates meal nutrition after an item update', () {
      final totals = MealRepository.calculateNutrition([
        _food(name: 'Rice', servings: 2),
        _food(
          name: 'Chicken',
          calories: 180,
          protein: 32,
          carbohydrates: 0,
          fat: 6,
        ),
      ]);

      expect(totals['calories'], 380);
      expect(totals['protein'], 52);
      expect(totals['carbohydrates'], 40);
      expect(totals['fat'], 16);
    });

    test('rejects an empty item list for updates', () {
      expect(
        () => MealRepository.validateItems(const <FoodItem>[]),
        throwsArgumentError,
      );
    });
  });
}
