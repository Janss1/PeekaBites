import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:peekabites_app/data/meal_photo_store.dart';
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
  late Directory photoDirectory;

  setUp(() async {
    photoDirectory = await Directory.systemTemp.createTemp('peekabites_photos');
    MealPhotoStore.instance = MealPhotoStore(directory: photoDirectory);
  });

  tearDown(() async {
    MealPhotoStore.instance = MealPhotoStore();
    if (await photoDirectory.exists()) {
      await photoDirectory.delete(recursive: true);
    }
  });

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

      expect(find.byType(ListTile), findsOneWidget);
      expect(find.textContaining('Rice, Chicken'), findsOneWidget);

      await tester.tap(find.byType(ListTile).first);
      await tester.pumpAndSettle();

      expect(find.text('Rice'), findsOneWidget);
      expect(find.text('Chicken'), findsOneWidget);
      expect(find.textContaining('multiple food items'), findsOneWidget);
      expect(find.byKey(const Key('meal-category-dropdown')), findsNothing);
      expect(find.byKey(const Key('edit-meal-item')), findsNothing);
      await tester.scrollUntilVisible(
        find.byKey(const Key('delete-meal')),
        300,
      );
      expect(find.byKey(const Key('delete-meal')), findsOneWidget);
    },
  );

  testWidgets('category chips filter the loaded meals', (tester) async {
    final firestore = FakeFirebaseFirestore();
    await _seedMeal(
      firestore,
      id: 'lunch',
      category: 'lunch',
      items: [_food(name: 'Rice')],
      calories: 200,
      protein: 10,
      carbohydrates: 40,
      fat: 4,
    );
    await _seedMeal(
      firestore,
      id: 'dinner',
      category: 'dinner',
      items: [_food(name: 'Soup')],
      calories: 120,
      protein: 5,
      carbohydrates: 20,
      fat: 3,
    );

    await tester.pumpWidget(_historyScreen(firestore));
    await tester.pumpAndSettle();

    expect(find.textContaining('Rice'), findsOneWidget);
    expect(find.textContaining('Soup'), findsOneWidget);

    await tester.tap(find.byKey(const Key('history-category-dinner')));
    await tester.pumpAndSettle();

    expect(find.textContaining('Rice'), findsNothing);
    expect(find.textContaining('Soup'), findsOneWidget);

    await tester.tap(find.byKey(const Key('history-category-all')));
    await tester.pumpAndSettle();

    expect(find.textContaining('Rice'), findsOneWidget);
    expect(find.textContaining('Soup'), findsOneWidget);
  });

  testWidgets('the date filter loads only the selected day', (tester) async {
    final firestore = FakeFirebaseFirestore();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day, 12);
    final yesterday = today.subtract(const Duration(days: 1));
    await _seedMeal(
      firestore,
      id: 'today',
      category: 'lunch',
      items: [_food(name: 'Today rice')],
      calories: 200,
      protein: 10,
      carbohydrates: 40,
      fat: 4,
      createdAt: today,
    );
    await _seedMeal(
      firestore,
      id: 'yesterday',
      category: 'dinner',
      items: [_food(name: 'Yesterday soup')],
      calories: 120,
      protein: 5,
      carbohydrates: 20,
      fat: 3,
      createdAt: yesterday,
    );

    await tester.pumpWidget(_historyScreen(firestore));
    await tester.pumpAndSettle();
    expect(find.textContaining('Today rice'), findsOneWidget);
    expect(find.textContaining('Yesterday soup'), findsOneWidget);

    await tester.tap(find.byKey(const Key('history-date-filter')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'OK'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Today rice'), findsOneWidget);
    expect(find.textContaining('Yesterday soup'), findsNothing);

    await tester.tap(find.byKey(const Key('history-clear-date')));
    await tester.pumpAndSettle();

    expect(find.textContaining('Today rice'), findsOneWidget);
    expect(find.textContaining('Yesterday soup'), findsOneWidget);
  });

  testWidgets('editing a one-item meal updates name, servings, and nutrition', (
    tester,
  ) async {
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
    await tester.tap(find.byType(ListTile).first);
    await tester.pumpAndSettle();

    final edit = find.byKey(const Key('edit-meal-item'));
    await tester.ensureVisible(edit);
    await tester.pumpAndSettle();
    await tester.tap(edit);
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('edit-meal-name')),
      'Brown rice',
    );
    await tester.enterText(find.byKey(const Key('edit-meal-servings')), '2');
    await tester.enterText(find.byKey(const Key('edit-meal-calories')), '150');
    await tester.tap(find.byKey(const Key('save-meal-item')));
    await tester.pumpAndSettle();

    final saved = await firestore
        .collection('users')
        .doc('user-1')
        .collection('meals')
        .doc('meal-1')
        .get();
    final data = saved.data()!;
    final item =
        (data['items'] as List<dynamic>).single as Map<String, dynamic>;
    expect(item['name'], 'Brown rice');
    expect(item['servings'], 2);
    expect(item['calories'], 300);
    expect(item['protein'], 20);
    expect(item['nutritionSource'], 'user_corrected');
    expect(data['calories'], 300);
    expect(data['protein'], 20);
    expect(find.text('Brown rice'), findsOneWidget);
    expect(find.text('2 servings'), findsOneWidget);
  });

  testWidgets('a one-item meal can change its category', (tester) async {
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
    await tester.tap(find.byType(ListTile).first);
    await tester.pumpAndSettle();

    final dropdown = find.byKey(const Key('meal-category-dropdown'));
    await tester.ensureVisible(dropdown);
    await tester.pumpAndSettle();
    await tester.tap(dropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dinner').last);
    await tester.pumpAndSettle();

    final save = find.byKey(const Key('save-meal-category'));
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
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
    await tester.tap(find.byType(ListTile).first);
    await tester.pumpAndSettle();

    final deleteMeal = find.byKey(const Key('delete-meal'));
    await tester.scrollUntilVisible(deleteMeal, 300);
    await tester.pumpAndSettle();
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

    expect(find.text('Rice'), findsOneWidget);
    expect(find.text('Soup'), findsNothing);
    expect(find.text('Load more meals'), findsOneWidget);

    await tester.tap(find.text('Load more meals'));
    await tester.pumpAndSettle();

    expect(find.text('Rice'), findsOneWidget);
    expect(find.text('Soup'), findsOneWidget);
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
    expect(find.text('Rice'), findsOneWidget);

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

    expect(find.text('Rice'), findsOneWidget);
    expect(find.text('Soup'), findsOneWidget);
  });
}
