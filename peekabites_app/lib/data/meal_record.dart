import 'package:cloud_firestore/cloud_firestore.dart';

class MealRecord {
  const MealRecord({
    required this.category,
    required this.foodNames,
    required this.calories,
    required this.protein,
    required this.carbohydrates,
    required this.fat,
    required this.createdAt,
  });

  final String category;
  final List<String> foodNames;
  final double calories;
  final double protein;
  final double carbohydrates;
  final double fat;
  final DateTime? createdAt;

  factory MealRecord.fromDocument(
    QueryDocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data();
    final rawItems = data['items'];
    if (rawItems is! List) {
      throw const FormatException('A saved meal has invalid food items.');
    }
    final foodNames = rawItems
        .map((item) {
          if (item is! Map || item['name'] is! String) {
            throw const FormatException(
              'A saved meal has an invalid food item.',
            );
          }
          return item['name']! as String;
        })
        .toList(growable: false);
    final category = data['category'];
    if (category is! String) {
      throw const FormatException('A saved meal has an invalid category.');
    }
    final timestamp = data['createdAt'];
    if (timestamp != null && timestamp is! Timestamp) {
      throw const FormatException('A saved meal has an invalid timestamp.');
    }

    return MealRecord(
      category: category,
      foodNames: foodNames,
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
