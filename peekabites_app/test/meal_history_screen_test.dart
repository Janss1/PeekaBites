import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:peekabites_app/data/meal_repository.dart';
import 'package:peekabites_app/screens/meal_history_screen.dart';

Map<String, Object> _food({
  required String name,
  double servings = 1,
  double calories = 200,
  double protein = 10,
  double carbohydrates = 40,
  double fat = 4,
}) {
  return {
    'name': name,
    'servingAmount': 1,
    'servingUnit': 'serving',
    'servings': servings,
    'calories': calories,
    'protein': protein,
    'carbohydrates': carbohydrates,
    'fat': fat,
    'nutritionSource': 'user_entered',
  };
}

Future<void> _seedMeal(
  FakeFirebaseFirestore firestore, {
  required String id,
  required String category,
  required List<Map<String, Object>> items,
  required double calories,
  required double protein,
  required double carbohydrates,
  required double fat,
  DateTime? createdAt,
}) async {
  await firestore
      .collection('users')
      .doc('user-1')
      .collection('meals')
      .doc(id)
      .set({
        'userId': 'user-1',
        'category': category,
        'items': items,
        'calories': calories,
        'protein': protein,
        'carbohydrates': carbohydrates,
        'fat': fat,
        'createdAt': Timestamp.fromDate(
          createdAt ?? DateTime.utc(2026, 12, 4, 8),
        ),
      });
}

Widget _historyScreen(
  FakeFirebaseFirestore firestore, {
  int pageSize = 20,
  int refreshToken = 0,
}) {
  return MaterialApp(
    home: Scaffold(
      body: MealHistoryScreen(
        userId: 'user-1',
        mealRepository: MealRepository(firestore: firestore),
        pageSize: pageSize,
        refreshToken: refreshToken,
      ),
    ),
  );
}

void main() {
  testWidgets(
    'history shows every food in a legacy multi-item meal and disables editing',
    (tester) async {
      final firestore = FakeFirebaseFirestore();
      await _seedMeal(
        firestore,
        id: 'legacy-multi',
        category: 'lunch',
        items: [
          _food(name: 'Rice'),
          _food(
            name: 'Chicken',
            calories: 150,
            protein: 20,
            carbohydrates: 0,
            fat: 5,
          ),
        ],
        calories: 350,
        protein: 30,
        carbohydrates: 40,
        fat: 9,
      );

      await tester.pumpWidget(_historyScreen(firestore));
      await tester.pumpAndSettle();

      expect(find.text('Lunch'), findsOneWidget);
      expect(find.textContaining('Rice, Chicken'), findsOneWidget);

      await tester.tap(find.text('Lunch'));
      await tester.pumpAndSettle();

      expect(find.text('Rice'), findsOneWidget);
      expect(find.text('Chicken'), findsOneWidget);
      expect(find.textContaining('multiple food items'), findsOneWidget);
      expect(find.byKey(const Key('meal-category-dropdown')), findsNothing);
      await tester.scrollUntilVisible(
        find.byKey(const Key('delete-meal')),
        300,
      );
      expect(find.byKey(const Key('delete-meal')), findsOneWidget);
    },
  );

  testWidgets('a single-item meal can change its category', (tester) async {
    final firestore = FakeFirebaseFirestore();
    await _seedMeal(
      firestore,
      id: 'meal-1',
      category: 'lunch',
      items: [_food(name: 'Rice')],
      calories: 200,
      protein: 10,
      carbohydrates: 40,
      fat: 4,
    );

    await tester.pumpWidget(_historyScreen(firestore));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lunch'));
    await tester.pumpAndSettle();

    final dropdown = find.byKey(const Key('meal-category-dropdown'));
    await tester.ensureVisible(dropdown);
    await tester.tap(dropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dinner').last);
    await tester.pumpAndSettle();

    final save = find.byKey(const Key('save-meal-category'));
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();

    final saved = await firestore
        .collection('users')
        .doc('user-1')
        .collection('meals')
        .doc('meal-1')
        .get();
    expect(saved.data()!['category'], 'dinner');
  });

  testWidgets('deleting a meal removes it from history', (tester) async {
    final firestore = FakeFirebaseFirestore();
    await _seedMeal(
      firestore,
      id: 'meal-1',
      category: 'lunch',
      items: [_food(name: 'Rice')],
      calories: 200,
      protein: 10,
      carbohydrates: 40,
      fat: 4,
    );

    await tester.pumpWidget(_historyScreen(firestore));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lunch'));
    await tester.pumpAndSettle();

    final deleteMeal = find.byKey(const Key('delete-meal'));
    await tester.scrollUntilVisible(deleteMeal, 300);
    await tester.tap(deleteMeal);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(
      (await firestore
              .collection('users')
              .doc('user-1')
              .collection('meals')
              .doc('meal-1')
              .get())
          .exists,
      isFalse,
    );
    expect(find.textContaining('No meals yet'), findsOneWidget);
  });

  testWidgets('history loads additional pages on demand', (tester) async {
    final firestore = FakeFirebaseFirestore();
    await _seedMeal(
      firestore,
      id: 'newest',
      category: 'lunch',
      items: [_food(name: 'Rice')],
      calories: 200,
      protein: 10,
      carbohydrates: 40,
      fat: 4,
      createdAt: DateTime.utc(2026, 12, 4, 8),
    );
    await _seedMeal(
      firestore,
      id: 'oldest',
      category: 'dinner',
      items: [_food(name: 'Soup')],
      calories: 120,
      protein: 5,
      carbohydrates: 20,
      fat: 3,
      createdAt: DateTime.utc(2026, 12, 3, 8),
    );

    await tester.pumpWidget(_historyScreen(firestore, pageSize: 1));
    await tester.pumpAndSettle();

    expect(find.text('Lunch'), findsOneWidget);
    expect(find.text('Dinner'), findsNothing);
    expect(find.text('Load more meals'), findsOneWidget);

    await tester.tap(find.text('Load more meals'));
    await tester.pumpAndSettle();

    expect(find.text('Lunch'), findsOneWidget);
    expect(find.text('Dinner'), findsOneWidget);
    expect(find.text('Load more meals'), findsNothing);
  });

  testWidgets('a refresh token reloads history after a new meal is saved', (
    tester,
  ) async {
    final firestore = FakeFirebaseFirestore();
    final repository = MealRepository(firestore: firestore);
    await _seedMeal(
      firestore,
      id: 'meal-1',
      category: 'lunch',
      items: [_food(name: 'Rice')],
      calories: 200,
      protein: 10,
      carbohydrates: 40,
      fat: 4,
    );

    Widget history({required int refreshToken}) => MaterialApp(
      home: Scaffold(
        body: MealHistoryScreen(
          userId: 'user-1',
          mealRepository: repository,
          refreshToken: refreshToken,
        ),
      ),
    );

    await tester.pumpWidget(history(refreshToken: 0));
    await tester.pumpAndSettle();
    expect(find.text('Lunch'), findsOneWidget);

    await _seedMeal(
      firestore,
      id: 'meal-2',
      category: 'dinner',
      items: [_food(name: 'Soup')],
      calories: 120,
      protein: 5,
      carbohydrates: 20,
      fat: 3,
    );
    await tester.pumpWidget(history(refreshToken: 1));
    await tester.pumpAndSettle();

    expect(find.text('Lunch'), findsOneWidget);
    expect(find.text('Dinner'), findsOneWidget);
  });
}
