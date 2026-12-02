import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

abstract interface class AuthRepository {
  Stream<AuthUser?> get authStateChanges;

  Future<void> register({required String email, required String password});

  Future<void> signIn({required String email, required String password});

  Future<void> signOut();
}

class AuthUser {
  const AuthUser({required this.uid, required this.email});

  final String uid;
  final String email;
}

class AuthFailure implements Exception {
  const AuthFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
  }) : _auth = auth ?? FirebaseAuth.instance,
       _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  @override
  Stream<AuthUser?> get authStateChanges => _auth.authStateChanges().map(
    (user) => user == null
        ? null
        : AuthUser(uid: user.uid, email: user.email ?? ''),
  );

  @override
  Future<void> register({
    required String email,
    required String password,
  }) async {
    late final User user;
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      final createdUser = credential.user;
      if (createdUser == null) {
        throw const AuthFailure(
          'We could not finish creating your account. Please try again.',
        );
      }
      user = createdUser;
    } on FirebaseAuthException catch (error) {
      throw AuthFailure(_messageFor(error.code));
    }

    try {
      await _firestore.collection('users').doc(user.uid).set({
        'email': user.email,
        'subscriptionTier': 'free',
        'createdAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException {
      try {
        await user.delete();
      } on FirebaseAuthException {
        throw const AuthFailure(
          'Your account was created, but setup could not be completed. '
          'Please contact support.',
        );
      }
      throw const AuthFailure(
        'We could not finish setting up your account. Please try again.',
      );
    }
  }

  @override
  Future<void> signIn({
    required String email,
    required String password,
  }) async {
    try {
      await _auth.signInWithEmailAndPassword(email: email, password: password);
    } on FirebaseAuthException catch (error) {
      throw AuthFailure(_messageFor(error.code));
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _auth.signOut();
    } on FirebaseAuthException catch (error) {
      throw AuthFailure(_messageFor(error.code));
    }
  }

  String _messageFor(String code) {
    return switch (code) {
      'email-already-in-use' => 'An account with this email already exists.',
      'invalid-email' => 'Enter a valid email address.',
      'weak-password' => 'Use a password with at least 6 characters.',
      'user-not-found' ||
      'wrong-password' ||
      'invalid-credential' => 'The email or password is incorrect.',
      'user-disabled' => 'This account has been disabled.',
      'too-many-requests' => 'Too many attempts. Please wait and try again.',
      'network-request-failed' =>
        'A network error occurred. Check your connection and try again.',
      'operation-not-allowed' =>
        'Email and password sign-in is not enabled for this project.',
      _ => 'Authentication failed. Please try again.',
    };
  }
}
