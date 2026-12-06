import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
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

Map<String, dynamic> _mealData({
  required String userId,
  required List<FoodItem> items,
  required DateTime createdAt,
  String category = 'lunch',
}) {
  return {
    'userId': userId,
    'category': category,
    'items': items.map((item) => item.toFirestore()).toList(),
    ...MealRepository.calculateNutrition(items),
    'createdAt': Timestamp.fromDate(createdAt),
  };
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

  group('MealRepository', () {
    late FakeFirebaseFirestore firestore;
    late MealRepository repository;

    setUp(() {
      firestore = FakeFirebaseFirestore();
      repository = MealRepository(firestore: firestore);
    });

    test('calculateNutrition applies servings once across all nutrients', () {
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

    test('updateMeal persists recalculated totals and updated items', () async {
      final createdAt = DateTime.utc(2026, 12, 4, 8);
      final meal = firestore
          .collection('users')
          .doc('user-1')
          .collection('meals')
          .doc('meal-1');
      await meal.set(
        _mealData(
          userId: 'user-1',
          items: [_food(name: 'Rice')],
          createdAt: createdAt,
        ),
      );

      final updatedItems = [
        _food(
          name: 'Rice',
          servings: 2,
          calories: 190,
          protein: 16,
          carbohydrates: 12,
          fat: 6,
        ),
      ];
      await repository.updateMeal(
        uid: 'user-1',
        mealId: 'meal-1',
        category: 'dinner',
        items: updatedItems,
      );

      final data = (await meal.get()).data()!;
      expect(data['category'], 'dinner');
      expect(data['userId'], 'user-1');
      expect(data['createdAt'], Timestamp.fromDate(createdAt));
      expect(
        data['items'],
        updatedItems.map((item) => item.toFirestore()).toList(),
      );
      expect(data['calories'], 380);
      expect(data['protein'], 32);
      expect(data['carbohydrates'], 24);
      expect(data['fat'], 12);
    });

    test('repeated update does not apply servings twice', () async {
      final meal = firestore
          .collection('users')
          .doc('user-1')
          .collection('meals')
          .doc('meal-1');
      await meal.set(
        _mealData(
          userId: 'user-1',
          items: [_food(name: 'Rice')],
          createdAt: DateTime.utc(2026, 12, 4, 8),
        ),
      );

      await repository.updateMeal(
        uid: 'user-1',
        mealId: 'meal-1',
        category: 'lunch',
        items: [_food(name: 'Rice', servings: 2)],
      );
      final storedItems = (await meal.get()).data()!['items'] as List<dynamic>;
      final storedItem = Map<String, dynamic>.from(
        storedItems.single as Map<dynamic, dynamic>,
      );
      await repository.updateMeal(
        uid: 'user-1',
        mealId: 'meal-1',
        category: 'lunch',
        items: [FoodItem.fromFirestore(storedItem)],
      );

      final data = (await meal.get()).data()!;
      expect(data['calories'], 200);
      expect((data['items'] as List<dynamic>).single['calories'], 200);
    });

    test('updateMeal rejects an empty item list', () async {
      await expectLater(
        repository.updateMeal(
          uid: 'user-1',
          mealId: 'meal-1',
          category: 'lunch',
          items: const <FoodItem>[],
        ),
        throwsArgumentError,
      );
    });

    test('saveMeal rejects multiple items before writing', () async {
      await expectLater(
        repository.saveMeal(
          uid: 'user-1',
          category: 'lunch',
          items: [
            _food(name: 'Rice'),
            _food(name: 'Chicken'),
          ],
        ),
        throwsArgumentError,
      );

      final meals = await firestore
          .collection('users')
          .doc('user-1')
          .collection('meals')
          .get();
      expect(meals.docs, isEmpty);
    });

    test(
      'saveMeal writes its server timestamp through the repository path',
      () async {
        await repository.saveMeal(
          uid: 'user-1',
          category: 'lunch',
          items: [_food(name: 'Rice', servings: 2)],
        );

        final meals = await firestore
            .collection('users')
            .doc('user-1')
            .collection('meals')
            .get();
        expect(meals.docs, hasLength(1));
        final savedMeal = meals.docs.single.data();
        expect(savedMeal['userId'], 'user-1');
        expect(savedMeal['createdAt'], isA<Timestamp>());
        expect(savedMeal['calories'], 200);
        expect(savedMeal['items'], hasLength(1));
      },
    );

    test('updateMeal rejects multiple items', () async {
      final meal = firestore
          .collection('users')
          .doc('user-1')
          .collection('meals')
          .doc('meal-1');
      await meal.set(
        _mealData(
          userId: 'user-1',
          items: [_food(name: 'Rice')],
          createdAt: DateTime.utc(2026, 12, 4, 8),
        ),
      );

      await expectLater(
        repository.updateMeal(
          uid: 'user-1',
          mealId: 'meal-1',
          category: 'lunch',
          items: [
            _food(name: 'Rice'),
            _food(name: 'Chicken'),
          ],
        ),
        throwsArgumentError,
      );
      expect((await meal.get()).data()!['items'], hasLength(1));
    });

    test('updateMeal does not create a missing meal', () async {
      final meal = firestore
          .collection('users')
          .doc('user-1')
          .collection('meals')
          .doc('missing');

      await expectLater(
        repository.updateMeal(
          uid: 'user-1',
          mealId: 'missing',
          category: 'lunch',
          items: [_food(name: 'Rice')],
        ),
        throwsA(isA<FirebaseException>()),
      );
      expect((await meal.get()).exists, isFalse);
    });

    test('deleteMeal deletes only the requested meal', () async {
      final userMeals = firestore
          .collection('users')
          .doc('user-1')
          .collection('meals');
      final otherUserMeal = firestore
          .collection('users')
          .doc('user-2')
          .collection('meals')
          .doc('meal-1');
      final createdAt = DateTime.utc(2026, 12, 4, 8);
      final data = _mealData(
        userId: 'user-1',
        items: [_food(name: 'Rice')],
        createdAt: createdAt,
      );
      await userMeals.doc('meal-1').set(data);
      await userMeals.doc('meal-2').set(data);
      await otherUserMeal.set({...data, 'userId': 'user-2'});

      await repository.deleteMeal(uid: 'user-1', mealId: 'meal-1');

      expect((await userMeals.doc('meal-1').get()).exists, isFalse);
      expect((await userMeals.doc('meal-2').get()).exists, isTrue);
      expect((await otherUserMeal.get()).exists, isTrue);
    });

    test('watchAll returns meals in descending creation-time order', () async {
      final meals = firestore
          .collection('users')
          .doc('user-1')
          .collection('meals');
      final items = [_food(name: 'Rice')];
      await meals
          .doc('oldest')
          .set(
            _mealData(
              userId: 'user-1',
              items: items,
              createdAt: DateTime.utc(2026, 12, 1),
            ),
          );
      await meals
          .doc('newest')
          .set(
            _mealData(
              userId: 'user-1',
              items: items,
              createdAt: DateTime.utc(2026, 12, 3),
            ),
          );
      await meals
          .doc('middle')
          .set(
            _mealData(
              userId: 'user-1',
              items: items,
              createdAt: DateTime.utc(2026, 12, 2),
            ),
          );

      final records = await repository.watchAll('user-1').first;

      expect(records.map((record) => record.mealId), [
        'newest',
        'middle',
        'oldest',
      ]);
    });

    test(
      'fetchHistoryPage returns cursor-based pages without duplicates',
      () async {
        final meals = firestore
            .collection('users')
            .doc('user-1')
            .collection('meals');
        final items = [_food(name: 'Rice')];
        for (final entry in {
          'oldest': DateTime.utc(2026, 12, 1),
          'middle': DateTime.utc(2026, 12, 2),
          'newest': DateTime.utc(2026, 12, 3),
        }.entries) {
          await meals
              .doc(entry.key)
              .set(
                _mealData(
                  userId: 'user-1',
                  items: items,
                  createdAt: entry.value,
                ),
              );
        }

        final firstPage = await repository.fetchHistoryPage(
          uid: 'user-1',
          pageSize: 2,
        );
        expect(firstPage.meals.map((record) => record.mealId), [
          'newest',
          'middle',
        ]);
        expect(firstPage.hasMore, isTrue);
        expect(firstPage.lastDocument?.id, 'middle');

        final secondPage = await repository.fetchHistoryPage(
          uid: 'user-1',
          pageSize: 2,
          startAfter: firstPage.lastDocument,
        );
        expect(secondPage.meals.map((record) => record.mealId), ['oldest']);
        expect(secondPage.hasMore, isFalse);
        expect(secondPage.lastDocument?.id, 'oldest');
      },
    );

    test('fetchHistoryPage filters meals to a single local day', () async {
      final meals = firestore
          .collection('users')
          .doc('user-1')
          .collection('meals');
      final items = [_food(name: 'Rice')];
      for (final entry in {
        'previous-day': DateTime(2026, 12, 3, 8),
        'same-day-morning': DateTime(2026, 12, 4, 8),
        'same-day-evening': DateTime(2026, 12, 4, 20),
      }.entries) {
        await meals
            .doc(entry.key)
            .set(
              _mealData(userId: 'user-1', items: items, createdAt: entry.value),
            );
      }

      final page = await repository.fetchHistoryPage(
        uid: 'user-1',
        pageSize: 20,
        day: DateTime(2026, 12, 4),
      );

      expect(page.meals.map((record) => record.mealId), [
        'same-day-evening',
        'same-day-morning',
      ]);
      expect(page.hasMore, isFalse);
    });

    test('updateMealCategory changes only the category', () async {
      final createdAt = DateTime.utc(2026, 12, 4, 8);
      final meal = firestore
          .collection('users')
          .doc('user-1')
          .collection('meals')
          .doc('meal-1');
      await meal.set(
        _mealData(
          userId: 'user-1',
          items: [_food(name: 'Rice', servings: 2)],
          createdAt: createdAt,
        ),
      );
      final before = (await meal.get()).data()!;

      await repository.updateMealCategory(
        uid: 'user-1',
        mealId: 'meal-1',
        category: 'dinner',
      );

      final after = (await meal.get()).data()!;
      expect(after['category'], 'dinner');
      expect(after['items'], before['items']);
      expect(after['createdAt'], before['createdAt']);
      expect(after['calories'], before['calories']);
      expect(after['protein'], before['protein']);
    });
  });
}
