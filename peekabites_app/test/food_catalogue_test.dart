import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:peekabites_app/data/food_catalogue.dart';
import 'package:peekabites_app/data/food_catalogue_service.dart';
import 'package:peekabites_app/data/user_profile.dart';

CatalogueFood _food({
  required String name,
  required int fdcId,
  required double calories,
  required double protein,
  Set<String> dietaryTags = const <String>{},
  Set<String> allergens = const <String>{},
}) => CatalogueFood(
  name: name,
  category: 'protein',
  fdcId: fdcId,
  dataSource: 'USDA FoodData Central',
  dataType: 'SR Legacy',
  usdaDescription: name,
  servingAmount: 100,
  servingUnit: 'g',
  caloriesPerServing: calories,
  proteinPerServing: protein,
  carbohydratesPerServing: 0,
  fatPerServing: 0,
  dietaryTags: dietaryTags,
  allergens: allergens,
);

FoodCatalogue _catalogue() => FoodCatalogue(
  version: 1,
  source: 'USDA FoodData Central',
  reviewedAt: null,
  note: 'Test catalogue',
  foods: [
    _food(
      name: 'Chicken breast, roasted',
      fdcId: 1,
      calories: 165,
      protein: 31,
      dietaryTags: {'gluten_free', 'dairy_free'},
    ),
    _food(
      name: 'Tofu, firm',
      fdcId: 2,
      calories: 144,
      protein: 17,
      dietaryTags: {'vegan', 'vegetarian', 'gluten_free', 'dairy_free'},
      allergens: {'soy'},
    ),
    _food(
      name: 'Lentils, cooked',
      fdcId: 3,
      calories: 116,
      protein: 9,
      dietaryTags: {'vegan', 'vegetarian', 'gluten_free', 'dairy_free'},
    ),
    _food(
      name: 'Whole-wheat bread',
      fdcId: 4,
      calories: 247,
      protein: 13,
      dietaryTags: {'vegetarian'},
      allergens: {'wheat', 'gluten'},
    ),
  ],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('FoodCatalogue', () {
    test('filters by diet and allergens and ranks by protein per calorie', () {
      final catalogue = _catalogue();

      final all = catalogue.recommendations();
      expect(all.map((food) => food.name), [
        'Chicken breast, roasted',
        'Tofu, firm',
        'Lentils, cooked',
        'Whole-wheat bread',
      ]);

      final vegan = catalogue.recommendations(
        dietaryPreference: DietaryPreference.vegan,
      );
      expect(vegan.map((food) => food.name), ['Tofu, firm', 'Lentils, cooked']);

      final veganWithoutSoy = catalogue.recommendations(
        dietaryPreference: DietaryPreference.vegan,
        allergens: {'soy'},
      );
      expect(veganWithoutSoy.map((food) => food.name), ['Lentils, cooked']);

      final vegetarianWithoutGluten = catalogue.recommendations(
        dietaryPreference: DietaryPreference.vegetarian,
        allergens: {'gluten', 'wheat'},
      );
      expect(vegetarianWithoutGluten.map((food) => food.name), [
        'Tofu, firm',
        'Lentils, cooked',
      ]);
    });

    test('respects the recommendation limit', () {
      expect(_catalogue().recommendations(limit: 2), hasLength(2));
      expect(_catalogue().recommendations(limit: 0), isEmpty);
    });

    test('parses catalogue JSON', () {
      final catalogue = FoodCatalogue.fromJsonString('''
{
  "version": 1,
  "source": "USDA FoodData Central",
  "reviewedAt": "2026-12-05",
  "note": "Test catalogue",
  "foods": [
    {
      "name": "Lentils, cooked",
      "category": "protein",
      "fdcId": 172421,
      "dataSource": "USDA FoodData Central",
      "dataType": "SR Legacy",
      "usdaDescription": "Lentils, mature seeds, cooked, boiled, without salt",
      "servingAmount": 100,
      "servingUnit": "g",
      "nutrition": {
        "calories": 116,
        "protein": 9.02,
        "carbohydrates": 20.1,
        "fat": 0.38
      },
      "dietaryTags": ["vegan", "vegetarian"],
      "allergens": [],
      "lastReviewed": "2026-12-05"
    }
  ]
}
''');

      expect(catalogue.version, 1);
      expect(catalogue.source, 'USDA FoodData Central');
      expect(catalogue.reviewedAt, DateTime(2026, 12, 5));
      expect(catalogue.foods, hasLength(1));
      expect(catalogue.foods.single.name, 'Lentils, cooked');
      expect(catalogue.foods.single.proteinPerServing, 9.02);
      expect(catalogue.foods.single.dietaryTags, {'vegan', 'vegetarian'});
    });

    test('rejects malformed catalogue JSON', () {
      expect(
        () => FoodCatalogue.fromJsonString('{"foods": "not a list"}'),
        throwsFormatException,
      );
      expect(
        () => FoodCatalogue.fromJsonString(
          '{"version":1,"source":"USDA","note":"","foods":[{"name":""}]}',
        ),
        throwsFormatException,
      );
    });

    test('bundled catalogue asset loads and is usable', () async {
      final catalogue = await FoodCatalogueService().load();

      expect(catalogue.foods, isNotEmpty);
      expect(catalogue.source, contains('USDA'));
      for (final food in catalogue.foods) {
        expect(food.fdcId, greaterThan(0));
        expect(food.caloriesPerServing, greaterThanOrEqualTo(0));
        expect(food.proteinPerServing, greaterThanOrEqualTo(0));
        expect(food.dietaryTags, isNotEmpty);
        expect(food.allergens.difference(allergenOptions.toSet()), isEmpty);
        expect(food.imageAsset, isNotNull);
        final image = await rootBundle.load(food.imageAsset!);
        expect(image.lengthInBytes, greaterThan(1000));
      }
      expect(
        catalogue.recommendations(
          dietaryPreference: DietaryPreference.vegan,
          allergens: {'soy'},
        ),
        isNotEmpty,
      );
    });
  });
}
