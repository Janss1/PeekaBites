import 'package:cloud_firestore/cloud_firestore.dart';

import 'food_item.dart';
import 'meal_record.dart';

class MealRepository {
  MealRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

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

  Future<void> saveMeal({
    required String uid,
    required String category,
    required List<FoodItem> items,
  }) async {
    if (items.isEmpty) {
      throw ArgumentError.value(items, 'items', 'A meal must include food.');
    }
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

    await _mealsFor(uid).add({
      'userId': uid,
      'category': category,
      'items': items.map((item) => item.toFirestore()).toList(),
      'calories': calories,
      'protein': protein,
      'carbohydrates': carbohydrates,
      'fat': fat,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }
}
