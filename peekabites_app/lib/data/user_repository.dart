import 'package:cloud_firestore/cloud_firestore.dart';

import 'user_profile.dart';

class UserRepository {
  UserRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  DocumentReference<Map<String, dynamic>> _user(String uid) =>
      _firestore.collection('users').doc(uid);

  Stream<UserProfile?> watchProfile(String uid) => _user(uid).snapshots().map(
    (snapshot) =>
        snapshot.exists ? UserProfile.fromMap(uid, snapshot.data()!) : null,
  );

  Future<UserProfile?> fetchProfile(String uid) async {
    final snapshot = await _user(uid).get();
    if (!snapshot.exists) return null;
    return UserProfile.fromMap(uid, snapshot.data()!);
  }

  Future<void> updateProfile({
    required String uid,
    required String displayName,
    required DietaryPreference dietaryPreference,
    required Set<String> allergens,
  }) async {
    validateProfileInput(displayName: displayName, allergens: allergens);
    final profile = UserProfile(
      uid: uid,
      email: '',
      displayName: displayName,
      dietaryPreference: dietaryPreference,
      allergens: allergens,
    );
    await _user(uid).update({
      ...profile.toUpdateMap(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}
