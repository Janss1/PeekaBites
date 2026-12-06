import 'package:cloud_firestore/cloud_firestore.dart';

/// Dietary preferences supported by the food recommendation catalogue.
enum DietaryPreference { none, vegetarian, vegan, pescatarian }

/// Allergens that can be excluded from food recommendations.
const allergenOptions = <String>[
  'milk',
  'egg',
  'fish',
  'shellfish',
  'peanuts',
  'tree_nuts',
  'wheat',
  'gluten',
  'soy',
  'sesame',
];

const _allergenOptionSet = <String>{
  'milk',
  'egg',
  'fish',
  'shellfish',
  'peanuts',
  'tree_nuts',
  'wheat',
  'gluten',
  'soy',
  'sesame',
};

DietaryPreference dietaryPreferenceFromStorage(Object? value) =>
    switch (value) {
      'vegetarian' => DietaryPreference.vegetarian,
      'vegan' => DietaryPreference.vegan,
      'pescatarian' => DietaryPreference.pescatarian,
      _ => DietaryPreference.none,
    };

String dietaryPreferenceLabel(DietaryPreference preference) =>
    switch (preference) {
      DietaryPreference.none => 'No restriction',
      DietaryPreference.vegetarian => 'Vegetarian',
      DietaryPreference.vegan => 'Vegan',
      DietaryPreference.pescatarian => 'Pescatarian',
    };

String allergenLabel(String allergen) => switch (allergen) {
  'tree_nuts' => 'Tree nuts',
  _ =>
    allergen.isEmpty
        ? allergen
        : '${allergen[0].toUpperCase()}${allergen.substring(1)}',
};

class UserProfile {
  const UserProfile({
    required this.uid,
    required this.email,
    required this.displayName,
    required this.dietaryPreference,
    required this.allergens,
    this.updatedAt,
  });

  final String uid;
  final String email;
  final String displayName;
  final DietaryPreference dietaryPreference;
  final Set<String> allergens;
  final DateTime? updatedAt;

  factory UserProfile.fromMap(String uid, Map<String, dynamic> data) {
    final rawAllergens = data['allergens'];
    final allergens = rawAllergens is List
        ? rawAllergens
              .whereType<String>()
              .where(_allergenOptionSet.contains)
              .toSet()
        : <String>{};
    final updatedAt = data['updatedAt'];

    return UserProfile(
      uid: uid,
      email: data['email'] is String ? data['email']! as String : '',
      displayName: data['displayName'] is String
          ? (data['displayName']! as String).trim()
          : '',
      dietaryPreference: dietaryPreferenceFromStorage(
        data['dietaryPreference'],
      ),
      allergens: Set<String>.unmodifiable(allergens),
      updatedAt: updatedAt is Timestamp ? updatedAt.toDate() : null,
    );
  }

  UserProfile copyWith({
    String? email,
    String? displayName,
    DietaryPreference? dietaryPreference,
    Set<String>? allergens,
    DateTime? updatedAt,
  }) => UserProfile(
    uid: uid,
    email: email ?? this.email,
    displayName: displayName ?? this.displayName,
    dietaryPreference: dietaryPreference ?? this.dietaryPreference,
    allergens: allergens ?? this.allergens,
    updatedAt: updatedAt ?? this.updatedAt,
  );

  Map<String, Object> toUpdateMap() => <String, Object>{
    'displayName': displayName.trim(),
    'dietaryPreference': dietaryPreference.name,
    'allergens': (allergens.toList()..sort()),
  };
}

class UserProfileValidationException implements Exception {
  const UserProfileValidationException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Validates profile values before they are written to Firestore.
///
/// The same limits are enforced by the Firestore rules.
void validateProfileInput({
  required String displayName,
  required Set<String> allergens,
}) {
  if (displayName.trim().length > 60) {
    throw const UserProfileValidationException(
      'Display name must be 60 characters or fewer.',
    );
  }
  final unknown = allergens.difference(_allergenOptionSet);
  if (unknown.isNotEmpty) {
    throw const UserProfileValidationException(
      'One or more selected allergens are not supported.',
    );
  }
}
