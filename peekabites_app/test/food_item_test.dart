import 'package:flutter_test/flutter_test.dart';
import 'package:peekabites_app/data/food_item.dart';
import 'package:peekabites_app/data/food_recognition_service.dart';

void main() {
  test('parses structured food estimates and marks them as AI estimates', () {
    final items = FoodRecognitionService.parseResponse('''
      {
        "items": [
          {
            "name": "Grilled chicken",
            "servingAmount": 120,
            "servingUnit": "g",
            "calories": 198,
            "protein": 37,
            "carbohydrates": 0,
            "fat": 4.3
          }
        ]
      }
    ''');

    expect(items, hasLength(1));
    expect(items.single.name, 'Grilled chicken');
    expect(items.single.nutritionSource, NutritionSource.aiEstimate);
    expect(items.single.servingAmount, 120);
  });

  test('rejects a response containing multiple food items', () {
    expect(
      () => FoodRecognitionService.parseResponse('''
      {
        "items": [
          {
            "name": "Grilled chicken",
            "servingAmount": 120,
            "servingUnit": "g",
            "calories": 198,
            "protein": 37,
            "carbohydrates": 0,
            "fat": 4.3
          },
          {
            "name": "Rice",
            "servingAmount": 150,
            "servingUnit": "g",
            "calories": 200,
            "protein": 4,
            "carbohydrates": 44,
            "fat": 0.5
          }
        ]
      }
    '''),
      throwsFormatException,
    );
  });

  test('scales nutrition proportionally with serving quantity', () {
    final item = FoodRecognitionService.parseResponse('''
      {
        "items": [
          {
            "name": "Rice",
            "servingAmount": 150,
            "servingUnit": "g",
            "calories": 200,
            "protein": 4,
            "carbohydrates": 44,
            "fat": 0.5
          }
        ]
      }
    ''').single.copyWith(servings: 1.5);

    expect(item.calories, 300);
    expect(item.protein, 6);
    expect(item.carbohydrates, 66);
    expect(item.fat, 0.75);
  });

  test('saves corrected per-serving values as user-corrected', () {
    final item =
        FoodRecognitionService.parseResponse('''
      {
        "items": [
          {
            "name": "Rice",
            "servingAmount": 150,
            "servingUnit": "g",
            "calories": 200,
            "protein": 4,
            "carbohydrates": 44,
            "fat": 0.5
          }
        ]
      }
    ''').single.copyWith(
          caloriesPerServing: 185,
          proteinPerServing: 3.8,
          nutritionSource: NutritionSource.userCorrected,
        );

    expect(item.caloriesPerServing, 185);
    expect(item.proteinPerServing, 3.8);
    expect(item.toFirestore()['nutritionSource'], 'user_corrected');
  });

  test('rejects invalid structured model responses', () {
    expect(
      () => FoodRecognitionService.parseResponse('{"items":[{"name":"Soup"}]}'),
      throwsFormatException,
    );
    expect(
      () => FoodRecognitionService.parseResponse('not JSON'),
      throwsFormatException,
    );
  });

  test('allows a valid no-food result', () {
    expect(FoodRecognitionService.parseResponse('{"items":[]}'), isEmpty);
  });
}
