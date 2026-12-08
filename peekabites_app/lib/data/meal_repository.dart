import 'package:cloud_firestore/cloud_firestore.dart';

import 'food_item.dart';
import 'meal_record.dart';

class MealHistoryPage {
  const MealHistoryPage({
    required this.meals,
    required this.hasMore,
    this.lastDocument,
  });

  final List<MealRecord> meals;
  final bool hasMore;
  final QueryDocumentSnapshot<Map<String, dynamic>>? lastDocument;
}

class MealRepository {
  MealRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  static const int defaultHistoryPageSize = 20;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> _mealsFor(String uid) =>
      _firestore.collection('users').doc(uid).collection('meals');

  Stream<List<MealRecord>> watchToday(String uid) {
    final now = DateTime.now();
    final startOfDay = DateTime(now.year, now.month, now.day);
    return _mealsFor(uid)
        .where(
          'createdAt',
          isGreaterThanOrEqualTo: Timestamp.fromDate(startOfDay),
        )
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map(MealRecord.fromDocument)
              .toList(growable: false),
        );
  }

  Stream<List<MealRecord>> watchRecent(String uid) => _mealsFor(uid)
      .orderBy('createdAt', descending: true)
      .limit(5)
      .snapshots()
      .map(
        (snapshot) =>
            snapshot.docs.map(MealRecord.fromDocument).toList(growable: false),
      );

  Stream<List<MealRecord>> watchAll(String uid) => _mealsFor(uid)
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map(
        (snapshot) =>
            snapshot.docs.map(MealRecord.fromDocument).toList(growable: false),
      );

  Future<MealHistoryPage> fetchHistoryPage({
    required String uid,
    int pageSize = defaultHistoryPageSize,
    QueryDocumentSnapshot<Map<String, dynamic>>? startAfter,
    DateTime? day,
  }) async {
    if (pageSize < 1) {
      throw ArgumentError.value(
        pageSize,
        'pageSize',
        'History page size must be at least one.',
      );
    }

    Query<Map<String, dynamic>> query = _mealsFor(uid)
        .orderBy('createdAt', descending: true);
    if (day != null) {
      final startOfDay = DateTime(day.year, day.month, day.day);
      final startOfNextDay = startOfDay.add(const Duration(days: 1));
      query = query
          .where(
            'createdAt',
            isGreaterThanOrEqualTo: Timestamp.fromDate(startOfDay),
          )
          .where('createdAt', isLessThan: Timestamp.fromDate(startOfNextDay));
    }
    query = query.limit(pageSize + 1);
    if (startAfter != null) {
      query = query.startAfterDocument(startAfter);
    }

    final snapshot = await query.get();
    final pageDocuments = snapshot.docs.take(pageSize).toList(growable: false);
    return MealHistoryPage(
      meals: pageDocuments.map(MealRecord.fromDocument).toList(growable: false),
      hasMore: snapshot.docs.length > pageSize,
      lastDocument: pageDocuments.isEmpty ? null : pageDocuments.last,
    );
  }

  /// Saves one meal and returns its new Firestore document ID.
  Future<String> saveMeal({
    required String uid,
    required String category,
    required List<FoodItem> items,
  }) async {
    validateItems(items);
    final calories = items.fold<double>(
      0,
      (total, item) => total + item.calories,
    );
    final protein = items.fold<double>(
      0,
      (total, item) => total + item.protein,
    );
    final carbohydrates = items.fold<double>(
      0,
      (total, item) => total + item.carbohydrates,
    );
    final fat = items.fold<double>(0, (total, item) => total + item.fat);

    final document = await _mealsFor(uid).add({
      'userId': uid,
      'category': category,
      'items': items.map((item) => item.toFirestore()).toList(),
      'calories': calories,
      'protein': protein,
      'carbohydrates': carbohydrates,
      'fat': fat,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return document.id;
  }

  static void validateItems(List<FoodItem> items) {
    if (items.length != 1) {
      throw ArgumentError.value(
        items,
        'items',
        'A meal must include exactly one food item.',
      );
    }
  }

  static Map<String, double> calculateNutrition(List<FoodItem> items) {
    return {
      'calories': items.fold<double>(0, (total, item) => total + item.calories),
      'protein': items.fold<double>(0, (total, item) => total + item.protein),
      'carbohydrates': items.fold<double>(
        0,
        (total, item) => total + item.carbohydrates,
      ),
      'fat': items.fold<double>(0, (total, item) => total + item.fat),
    };
  }

  Future<void> updateMeal({
    required String uid,
    required String mealId,
    required String category,
    required List<FoodItem> items,
  }) async {
    validateItems(items);

    final totals = calculateNutrition(items);
    await _mealsFor(uid).doc(mealId).update({
      'category': category,
      'items': items.map((item) => item.toFirestore()).toList(),
      'calories': totals['calories']!,
      'protein': totals['protein']!,
      'carbohydrates': totals['carbohydrates']!,
      'fat': totals['fat']!,
    });
  }

  Future<void> updateMealCategory({
    required String uid,
    required String mealId,
    required String category,
  }) async {
    await _mealsFor(uid).doc(mealId).update({'category': category});
  }

  Future<void> deleteMeal({required String uid, required String mealId}) async {
    await _mealsFor(uid).doc(mealId).delete();
  }
}
