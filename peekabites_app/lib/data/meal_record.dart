import 'package:cloud_firestore/cloud_firestore.dart';

import 'food_item.dart';

class MealRecord {
  const MealRecord({
    required this.category,
    required this.foodNames,
    required this.calories,
    required this.protein,
    required this.carbohydrates,
    required this.fat,
    required this.createdAt,
    this.mealId,
    this.items = const <FoodItem>[],
  });

  final String? mealId;
  final String category;
  final List<String> foodNames;
  final List<FoodItem> items;
  final double calories;
  final double protein;
  final double carbohydrates;
  final double fat;
  final DateTime? createdAt;

  factory MealRecord.fromDocument(
    QueryDocumentSnapshot<Map<String, dynamic>> document,
  ) {
    return fromMap(document.data(), mealId: document.id);
  }

  static MealRecord fromMap(Map<String, dynamic> data, {String? mealId}) {
    final rawItems = data['items'];
    if (rawItems is! List) {
      throw const FormatException('A saved meal has invalid food items.');
    }

    final completeItems = <FoodItem>[];
    final foodNames = <String>[];
    for (final item in rawItems) {
      if (item is! Map) {
        throw const FormatException('A saved meal has an invalid food item.');
      }
      final name = item['name'];
      if (name is! String || name.trim().isEmpty) {
        throw const FormatException('A saved meal has an invalid food item.');
      }

      completeItems.add(
        FoodItem.fromFirestore(Map<String, dynamic>.from(item)),
      );
      foodNames.add(name.trim());
    }

    final category = data['category'];
    if (category is! String) {
      throw const FormatException('A saved meal has an invalid category.');
    }
    final timestamp = data['createdAt'];
    if (timestamp != null && timestamp is! Timestamp) {
      throw const FormatException('A saved meal has an invalid timestamp.');
    }

    return MealRecord(
      mealId: mealId,
      category: category,
      foodNames: List<String>.unmodifiable(foodNames),
      items: List<FoodItem>.unmodifiable(completeItems),
      calories: _number(data['calories'], 'calories'),
      protein: _number(data['protein'], 'protein'),
      carbohydrates: _number(data['carbohydrates'], 'carbohydrates'),
      fat: _number(data['fat'], 'fat'),
      createdAt: (timestamp as Timestamp?)?.toDate(),
    );
  }

  static double _number(Object? value, String field) {
    if (value is num && value.isFinite) return value.toDouble();
    throw FormatException('A saved meal has invalid $field.');
  }
}
