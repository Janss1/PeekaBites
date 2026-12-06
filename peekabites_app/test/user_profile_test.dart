import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:peekabites_app/data/user_profile.dart';

void main() {
  group('UserProfile', () {
    test('parses profile fields and ignores unsupported allergens', () {
      final profile = UserProfile.fromMap('user-1', {
        'email': 'person@example.com',
        'displayName': '  Sam  ',
        'dietaryPreference': 'vegetarian',
        'allergens': ['milk', 'unknown', 'soy'],
        'updatedAt': Timestamp.fromDate(DateTime.utc(2026, 12, 5, 10)),
      });

      expect(profile.uid, 'user-1');
      expect(profile.email, 'person@example.com');
      expect(profile.displayName, 'Sam');
      expect(profile.dietaryPreference, DietaryPreference.vegetarian);
      expect(profile.allergens, {'milk', 'soy'});
      expect(profile.updatedAt?.toUtc(), DateTime.utc(2026, 12, 5, 10));
    });

    test('unknown dietary values fall back to no restriction', () {
      final profile = UserProfile.fromMap('user-1', {
        'email': 'person@example.com',
        'dietaryPreference': 'keto',
      });

      expect(profile.dietaryPreference, DietaryPreference.none);
      expect(profile.allergens, isEmpty);
    });

    test('toUpdateMap trims the display name and sorts allergens', () {
      final profile = UserProfile(
        uid: 'user-1',
        email: 'person@example.com',
        displayName: '  Sam  ',
        dietaryPreference: DietaryPreference.vegan,
        allergens: {'soy', 'milk'},
      );

      expect(profile.toUpdateMap(), {
        'displayName': 'Sam',
        'dietaryPreference': 'vegan',
        'allergens': ['milk', 'soy'],
      });
    });
  });

  group('validateProfileInput', () {
    test('rejects display names longer than 60 characters', () {
      expect(
        () => validateProfileInput(displayName: 'a' * 61, allergens: {}),
        throwsA(isA<UserProfileValidationException>()),
      );
    });

    test('rejects unsupported allergens', () {
      expect(
        () => validateProfileInput(
          displayName: 'Sam',
          allergens: {'milk', 'not-an-allergen'},
        ),
        throwsA(isA<UserProfileValidationException>()),
      );
    });

    test('accepts valid profile values', () {
      expect(
        () => validateProfileInput(
          displayName: 'Sam',
          allergens: {'milk', 'soy'},
        ),
        returnsNormally,
      );
    });
  });
}
