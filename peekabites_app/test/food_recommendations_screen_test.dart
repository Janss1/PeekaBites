import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:peekabites_app/data/food_catalogue.dart';
import 'package:peekabites_app/data/food_catalogue_service.dart';
import 'package:peekabites_app/data/meal_repository.dart';
import 'package:peekabites_app/data/user_repository.dart';
import 'package:peekabites_app/screens/food_recommendations_screen.dart';

CatalogueFood _food({
  required String name,
  required int fdcId,
  required double calories,
  required double protein,
  required double carbohydrates,
  required double fat,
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
  carbohydratesPerServing: carbohydrates,
  fatPerServing: fat,
  dietaryTags: dietaryTags,
  allergens: allergens,
);

FoodCatalogue _catalogue(List<CatalogueFood> foods) => FoodCatalogue(
  version: 1,
  source: 'USDA FoodData Central',
  reviewedAt: null,
  note: 'Test catalogue',
  foods: foods,
);

class _FakeCatalogueService extends FoodCatalogueService {
  _FakeCatalogueService(this.catalogue);

  final FoodCatalogue catalogue;

  @override
  Future<FoodCatalogue> load() async => catalogue;
}

Future<void> _seedUser(
  FakeFirebaseFirestore firestore, {
  String dietaryPreference = 'vegan',
  List<String> allergens = const ['soy'],
}) async {
  await firestore.collection('users').doc('user-1').set({
    'email': 'person@example.com',
    'subscriptionTier': 'free',
    'createdAt': Timestamp.fromDate(DateTime.utc(2026, 1, 1)),
    'displayName': 'Sam',
    'dietaryPreference': dietaryPreference,
    'allergens': allergens,
    'updatedAt': Timestamp.fromDate(DateTime.utc(2026, 1, 2)),
  });
}

Widget _screen(FakeFirebaseFirestore firestore, FoodCatalogue catalogue) =>
    MaterialApp(
      home: FoodRecommendationsScreen(
        userId: 'user-1',
        mealRepository: MealRepository(firestore: firestore),
        userRepository: UserRepository(firestore: firestore),
        catalogueService: _FakeCatalogueService(catalogue),
      ),
    );

void main() {
  testWidgets('recommendations respect diet and allergens and can be logged', (
    tester,
  ) async {
    final firestore = FakeFirebaseFirestore();
    await _seedUser(firestore);
    final catalogue = _catalogue([
      _food(
        name: 'Chicken breast, roasted',
        fdcId: 1,
        calories: 165,
        protein: 31,
        carbohydrates: 0,
        fat: 3.6,
        dietaryTags: {'gluten_free', 'dairy_free'},
      ),
      _food(
        name: 'Tofu, firm',
        fdcId: 2,
        calories: 144,
        protein: 17,
        carbohydrates: 2.8,
        fat: 8.7,
        dietaryTags: {'vegan', 'vegetarian', 'gluten_free', 'dairy_free'},
        allergens: {'soy'},
      ),
      _food(
        name: 'Lentils, cooked',
        fdcId: 3,
        calories: 116,
        protein: 9,
        carbohydrates: 20,
        fat: 0.4,
        dietaryTags: {'vegan', 'vegetarian', 'gluten_free', 'dairy_free'},
      ),
    ]);

    await tester.pumpWidget(_screen(firestore, catalogue));
    await tester.pumpAndSettle();

    expect(find.textContaining('Diet: Vegan'), findsOneWidget);
    expect(find.text('Lentils, cooked'), findsOneWidget);
    expect(find.text('Tofu, firm'), findsNothing);
    expect(find.text('Chicken breast, roasted'), findsNothing);

    await tester.tap(find.byKey(const Key('recommendation-add-3')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('recommendation-servings')),
      '2',
    );
    await tester.tap(find.byKey(const Key('recommendation-save')));
    await tester.pumpAndSettle();

    final meals = await firestore
        .collection('users')
        .doc('user-1')
        .collection('meals')
        .get();
    expect(meals.docs, hasLength(1));
    final meal = meals.docs.single.data();
    final item =
        (meal['items'] as List<dynamic>).single as Map<String, dynamic>;
    expect(meal['category'], 'lunch');
    expect(meal['userId'], 'user-1');
    expect(item['name'], 'Lentils, cooked');
    expect(item['servings'], 2);
    expect(item['calories'], 232);
    expect(item['nutritionSource'], 'usda');
    expect(item['fdcId'], 3);
    expect(meal['calories'], 232);
    expect(find.text('Added Lentils, cooked to lunch.'), findsOneWidget);
  });

  testWidgets('preference changes update ideas without signing out', (
    tester,
  ) async {
    final firestore = FakeFirebaseFirestore();
    await _seedUser(firestore);
    final catalogue = _catalogue([
      _food(
        name: 'Tofu, firm',
        fdcId: 2,
        calories: 144,
        protein: 17,
        carbohydrates: 2.8,
        fat: 8.7,
        dietaryTags: {'vegan', 'vegetarian', 'gluten_free', 'dairy_free'},
        allergens: {'soy'},
      ),
      _food(
        name: 'Lentils, cooked',
        fdcId: 3,
        calories: 116,
        protein: 9,
        carbohydrates: 20,
        fat: 0.4,
        dietaryTags: {'vegan', 'vegetarian', 'gluten_free', 'dairy_free'},
      ),
    ]);

    await tester.pumpWidget(_screen(firestore, catalogue));
    await tester.pumpAndSettle();

    expect(find.text('Lentils, cooked'), findsOneWidget);
    expect(find.text('Tofu, firm'), findsNothing);

    await firestore.collection('users').doc('user-1').update({
      'allergens': <String>[],
    });
    await tester.pumpAndSettle();

    expect(find.text('Tofu, firm'), findsOneWidget);
    expect(find.textContaining('no allergens selected'), findsOneWidget);
  });

  testWidgets('allergen lists wrap inside narrow cards', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final firestore = FakeFirebaseFirestore();
    await _seedUser(
      firestore,
      dietaryPreference: 'none',
      allergens: const <String>[],
    );
    final catalogue = _catalogue([
      _food(
        name: 'Allergen sampler',
        fdcId: 9,
        calories: 200,
        protein: 10,
        carbohydrates: 20,
        fat: 8,
        dietaryTags: const {'vegetarian'},
        allergens: const {'milk', 'soy', 'wheat', 'peanut', 'tree_nut'},
      ),
    ]);

    await tester.pumpWidget(_screen(firestore, catalogue));
    await tester.pumpAndSettle();

    expect(find.text('Allergen sampler'), findsOneWidget);
    expect(find.textContaining('Contains:'), findsOneWidget);
    expect(find.textContaining('Also:'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'recommendations show an empty state when everything is filtered',
    (tester) async {
      final firestore = FakeFirebaseFirestore();
      await _seedUser(firestore);
      final catalogue = _catalogue([
        _food(
          name: 'Chicken breast, roasted',
          fdcId: 1,
          calories: 165,
          protein: 31,
          carbohydrates: 0,
          fat: 3.6,
          dietaryTags: {'gluten_free', 'dairy_free'},
        ),
      ]);

      await tester.pumpWidget(_screen(firestore, catalogue));
      await tester.pumpAndSettle();

      expect(
        find.textContaining('No foods match your preferences'),
        findsOneWidget,
      );
    },
  );
}
