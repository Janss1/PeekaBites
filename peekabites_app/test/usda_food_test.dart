import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:peekabites_app/data/food_item.dart';
import 'package:peekabites_app/data/usda_food.dart';
import 'package:peekabites_app/data/usda_food_service.dart';

Map<String, dynamic> _nutrient(
  int id,
  String name,
  Object? amount, {
  String unit = 'g',
}) => {
  'amount': amount,
  'nutrient': {'id': id, 'name': name, 'unitName': unit},
};

Map<String, dynamic> _foundationDetails({
  Object? calories = 52,
  Object? protein = 0.5,
  Object? carbohydrates = 14,
  Object? fat = 0.2,
}) => {
  'fdcId': 100,
  'description': 'Apple, raw',
  'dataType': 'Foundation',
  'foodPortions': [
    {'gramWeight': 140, 'amount': 1, 'portionDescription': '1 medium'},
  ],
  'foodNutrients': [
    _nutrient(1008, 'Energy', calories, unit: 'kcal'),
    _nutrient(1003, 'Protein', protein),
    _nutrient(1005, 'Carbohydrate, by difference', carbohydrates),
    _nutrient(1004, 'Total lipid (fat)', fat),
    _nutrient(9999, 'Unrelated nutrient', 88),
  ],
};

void main() {
  group('USDA food models', () {
    test('parses search results with brand and serving metadata', () {
      final result = UsdaFoodSearchResult.fromJson({
        'fdcId': 123,
        'description': 'CHEDDAR CHEESE',
        'dataType': 'Branded',
        'brandOwner': 'Example Foods',
        'brandName': 'Example',
        'servingSize': 28,
        'servingSizeUnit': 'g',
      });

      expect(result.fdcId, 123);
      expect(result.description, 'CHEDDAR CHEESE');
      expect(result.brandOwner, 'Example Foods');
      expect(result.brandName, 'Example');
      expect(result.servingSize, 28);
      expect(result.servingSizeUnit, 'g');
    });

    test('normalizes Foundation nutrients to a USDA gram portion', () {
      final details = UsdaFoodDetails.fromJson(_foundationDetails());

      expect(details.nutritionBasis, UsdaNutritionBasis.foodPortion);
      expect(details.servingAmount, 140);
      expect(details.servingUnit, 'g');
      expect(details.nutrition.calories, closeTo(72.8, 0.001));
      expect(details.nutrition.protein, closeTo(0.7, 0.001));
      expect(details.nutrition.carbohydrates, closeTo(19.6, 0.001));
      expect(details.nutrition.fat, closeTo(0.28, 0.001));
    });

    test('uses branded label nutrients for the stated serving', () {
      final details = UsdaFoodDetails.fromJson({
        'fdcId': 200,
        'description': 'CHEDDAR CHEESE',
        'dataType': 'Branded',
        'brandOwner': 'Example Foods',
        'servingSize': 28,
        'servingSizeUnit': 'g',
        'labelNutrients': {
          'calories': {'value': 110},
          'protein': {'value': 6},
          'carbohydrates': {'value': 1},
          'fat': {'value': 8},
        },
        'foodNutrients': [
          _nutrient(1008, 'Energy', 393, unit: 'kcal'),
          _nutrient(1003, 'Protein', 21.43),
          _nutrient(1005, 'Carbohydrate, by difference', 3.57),
          _nutrient(1004, 'Total lipid (fat)', 28.57),
        ],
      });

      expect(details.nutritionBasis, UsdaNutritionBasis.brandedLabelServing);
      expect(details.servingAmount, 28);
      expect(details.nutrition.calories, 110);
      expect(details.nutrition.protein, 6);
      expect(details.nutrition.carbohydrates, 1);
      expect(details.nutrition.fat, 8);
    });

    test('falls back to per-100-g branded values when labels are missing', () {
      final details = UsdaFoodDetails.fromJson({
        'fdcId': 201,
        'description': 'Branded food',
        'dataType': 'Branded',
        'servingSize': 28,
        'servingSizeUnit': 'g',
        'foodNutrients': [
          _nutrient(1008, 'Energy', 393, unit: 'kcal'),
          _nutrient(1003, 'Protein', 21.43),
          _nutrient(1005, 'Carbohydrate, by difference', 3.57),
          _nutrient(1004, 'Total lipid (fat)', 28.57),
        ],
      });

      expect(details.nutritionBasis, UsdaNutritionBasis.per100Grams);
      expect(details.nutrition.calories, closeTo(110.04, 0.001));
      expect(details.nutrition.protein, closeTo(6.0004, 0.001));
    });

    test('leaves missing and invalid nutrients unavailable', () {
      final details = UsdaFoodDetails.fromJson(
        _foundationDetails(
          calories: -1,
          protein: 'not-a-number',
          carbohydrates: 14,
          fat: null,
        ),
      );

      expect(details.nutrition.calories, isNull);
      expect(details.nutrition.protein, isNull);
      expect(details.nutrition.carbohydrates, closeTo(19.6, 0.001));
      expect(details.nutrition.fat, isNull);
      expect(details.hasCompleteNutrition, isFalse);
      expect(() => details.toFoodItem(), throwsStateError);
    });

    test('converts nutrient units and rejects unsupported units', () {
      final nutrients = UsdaNutrition.fromPer100Grams([
        UsdaNutrient.fromJson({
          'amount': 418.4,
          'nutrient': {'id': 1008, 'unitName': 'kJ'},
        }),
        UsdaNutrient.fromJson({
          'amount': 500,
          'nutrient': {'id': 1003, 'unitName': 'mg'},
        }),
        UsdaNutrient.fromJson({
          'amount': 3,
          'nutrient': {'id': 1004, 'unitName': 'oz'},
        }),
        UsdaNutrient.fromJson({
          'amount': 10,
          'nutrient': {'id': 1005, 'unitName': 'g'},
        }),
      ]);

      expect(nutrients.calories, closeTo(100, 0.001));
      expect(nutrients.protein, 0.5);
      expect(nutrients.fat, isNull);
      expect(nutrients.carbohydrates, 10);
    });

    test('rejects invalid search result identity', () {
      expect(
        () => UsdaFoodSearchResult.fromJson({
          'fdcId': 'bad',
          'description': 'Food',
          'dataType': 'Foundation',
        }),
        throwsFormatException,
      );
    });

    test('normalizes to FoodItem and preserves USDA metadata', () {
      final item = UsdaFoodDetails.fromJson(_foundationDetails())
          .toFoodItem()
          .copyWith(servings: 1.5);
      final saved = item.toFirestore();
      final restored = FoodItem.fromFirestore(saved);

      expect(item.nutritionSource, NutritionSource.usda);
      expect(item.caloriesPerServing, closeTo(72.8, 0.001));
      expect(item.calories, closeTo(109.2, 0.001));
      expect(saved['fdcId'], 100);
      expect(saved['usdaDataType'], 'Foundation');
      expect(saved['usdaDescription'], 'Apple, raw');
      expect(restored.fdcId, 100);
      expect(restored.usdaDataType, 'Foundation');
      expect(restored.nutritionSource, NutritionSource.usda);
      expect(restored.caloriesPerServing, closeTo(72.8, 0.001));
      expect(restored.calories, closeTo(109.2, 0.001));
    });

    test('preserves USDA reference when nutrition is user-corrected', () {
      final item = UsdaFoodDetails.fromJson(
        _foundationDetails(),
      ).toFoodItem(caloriesPerServing: 75, userSuppliedMissingNutrition: true);
      final restored = FoodItem.fromFirestore(item.toFirestore());

      expect(restored.nutritionSource, NutritionSource.userCorrected);
      expect(restored.fdcId, 100);
      expect(restored.usdaDescription, 'Apple, raw');
    });

    test('deserializes older food maps without USDA metadata', () {
      final item = FoodItem.fromFirestore({
        'name': 'Old saved food',
        'servings': 2,
        'calories': 300,
        'protein': 12,
        'carbohydrates': 40,
        'fat': 8,
      });

      expect(item.nutritionSource, NutritionSource.userEntered);
      expect(item.fdcId, isNull);
      expect(item.caloriesPerServing, 150);
      expect(item.calories, 300);
    });
  });

  group('USDA HTTP service', () {
    test(
      'posts search requests and deduplicates identical in-flight queries',
      () async {
        var requests = 0;
        final client = MockClient((request) async {
          requests++;
          expect(request.method, 'POST');
          expect(request.url.path, '/fdc/v1/foods/search');
          expect(request.url.queryParameters['api_key'], 'test-key');
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          expect(body['query'], 'apple');
          expect(body['dataType'], [
            'Foundation',
            'SR Legacy',
            'Survey (FNDDS)',
            'Branded',
          ]);
          return http.Response(
            jsonEncode({
              'foods': [
                {
                  'fdcId': 100,
                  'description': 'Apple, raw',
                  'dataType': 'Foundation',
                },
              ],
            }),
            200,
          );
        });
        final service = UsdaFoodService(client: client, apiKey: 'test-key');

        final results = await Future.wait([
          service.searchFoods(' apple '),
          service.searchFoods('APPLE'),
        ]);

        expect(requests, 1);
        expect(results.first.single.description, 'Apple, raw');
        expect(results.last.single.fdcId, 100);
        service.close();
      },
    );

    test('retrieves and caches food details by FDC ID', () async {
      var requests = 0;
      final client = MockClient((request) async {
        requests++;
        expect(request.method, 'GET');
        expect(request.url.path, '/fdc/v1/food/100');
        return http.Response(jsonEncode(_foundationDetails()), 200);
      });
      final service = UsdaFoodService(client: client);

      final first = await service.getFoodDetails(100);
      final second = await service.getFoodDetails(100);

      expect(requests, 1);
      expect(first.fdcId, second.fdcId);
      service.close();
    });

    test('limits USDA search results to the configured page size', () async {
      final service = UsdaFoodService(
        client: MockClient(
          (_) async => http.Response(
            jsonEncode({
              'foods': List.generate(
                UsdaFoodService.searchResultLimit + 5,
                (index) => {
                  'fdcId': index + 1,
                  'description': 'Food $index',
                  'dataType': 'Foundation',
                },
              ),
            }),
            200,
          ),
        ),
      );

      final results = await service.searchFoods('food');

      expect(results, hasLength(UsdaFoodService.searchResultLimit));
      service.close();
    });

    test('ships a non-demo USDA API key that can be overridden', () {
      expect(UsdaFoodService.defaultApiKey, isNotEmpty);
      expect(UsdaFoodService.defaultApiKey, isNot('DEMO_KEY'));
    });

    test('reports USDA rate limiting', () async {
      final service = UsdaFoodService(
        client: MockClient((_) async => http.Response('rate limited', 429)),
      );

      await expectLater(
        service.searchFoods('rice'),
        throwsA(
          isA<UsdaFoodServiceException>().having(
            (error) => error.kind,
            'kind',
            UsdaFoodServiceError.rateLimited,
          ),
        ),
      );
      service.close();
    });

    test('reports rejected USDA API keys', () async {
      final service = UsdaFoodService(
        client: MockClient((_) async => http.Response('forbidden', 403)),
      );

      await expectLater(
        service.searchFoods('rice'),
        throwsA(
          isA<UsdaFoodServiceException>().having(
            (error) => error.kind,
            'kind',
            UsdaFoodServiceError.unauthorized,
          ),
        ),
      );
      service.close();
    });

    test('reports malformed USDA responses explicitly', () async {
      final service = UsdaFoodService(
        client: MockClient((_) async => http.Response('not json', 200)),
      );

      await expectLater(
        service.searchFoods('rice'),
        throwsA(
          isA<UsdaFoodServiceException>().having(
            (error) => error.kind,
            'kind',
            UsdaFoodServiceError.invalidResponse,
          ),
        ),
      );
      service.close();
    });

    test('reports network errors without returning fallback data', () async {
      final service = UsdaFoodService(
        client: MockClient((_) async {
          throw http.ClientException('offline');
        }),
      );

      await expectLater(
        service.searchFoods('rice'),
        throwsA(
          isA<UsdaFoodServiceException>().having(
            (error) => error.kind,
            'kind',
            UsdaFoodServiceError.network,
          ),
        ),
      );
      service.close();
    });
  });
}
