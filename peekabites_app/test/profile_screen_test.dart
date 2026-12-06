import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:peekabites_app/data/user_repository.dart';
import 'package:peekabites_app/screens/profile_screen.dart';

Widget _profileScreen(FakeFirebaseFirestore firestore) => MaterialApp(
  home: Scaffold(
    body: ProfileScreen(
      userId: 'user-1',
      email: 'fallback@example.com',
      userRepository: UserRepository(firestore: firestore),
    ),
  ),
);

Future<void> _seedUser(FakeFirebaseFirestore firestore) async {
  await firestore.collection('users').doc('user-1').set({
    'email': 'person@example.com',
    'subscriptionTier': 'free',
    'createdAt': Timestamp.fromDate(DateTime.utc(2026, 1, 1)),
    'displayName': 'Sam',
    'dietaryPreference': 'vegetarian',
    'allergens': ['milk'],
    'updatedAt': Timestamp.fromDate(DateTime.utc(2026, 1, 2)),
  });
}

void main() {
  testWidgets('profile overview exposes one edit action', (tester) async {
    final firestore = FakeFirebaseFirestore();
    await _seedUser(firestore);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ProfileOverviewScreen(
            userId: 'user-1',
            email: 'fallback@example.com',
            userRepository: UserRepository(firestore: firestore),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Dietary preference'), findsOneWidget);
    expect(find.text('Allergens to avoid'), findsOneWidget);
    expect(find.text('Display name'), findsOneWidget);
    expect(find.byKey(const Key('profile-edit')), findsOneWidget);
    expect(find.byIcon(Icons.chevron_right_rounded), findsNothing);

    await tester.tap(find.byKey(const Key('profile-edit')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('profile-display-name')), findsOneWidget);
  });

  testWidgets('profile loads saved values and saves preferences', (
    tester,
  ) async {
    final firestore = FakeFirebaseFirestore();
    await _seedUser(firestore);

    await tester.pumpWidget(_profileScreen(firestore));
    await tester.pumpAndSettle();

    expect(find.text('person@example.com'), findsOneWidget);
    expect(find.text('Sam'), findsOneWidget);
    expect(find.text('Vegetarian'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('profile-display-name')),
      'Sam Taylor',
    );
    await tester.tap(find.byKey(const Key('profile-diet')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vegan').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-allergen-milk')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-allergen-soy')));
    await tester.pumpAndSettle();
    final save = find.byKey(const Key('profile-save'));
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();

    final saved = await firestore.collection('users').doc('user-1').get();
    final data = saved.data()!;
    expect(data['displayName'], 'Sam Taylor');
    expect(data['dietaryPreference'], 'vegan');
    expect(data['allergens'], ['soy']);
    expect(data['email'], 'person@example.com');
    expect(data['subscriptionTier'], 'free');
    expect(find.text('Profile saved.'), findsOneWidget);
  });

  testWidgets('profile shows the sign-in email when the document has none', (
    tester,
  ) async {
    final firestore = FakeFirebaseFirestore();
    await firestore.collection('users').doc('user-1').set({
      'subscriptionTier': 'free',
      'createdAt': Timestamp.fromDate(DateTime.utc(2026, 1, 1)),
    });

    await tester.pumpWidget(_profileScreen(firestore));
    await tester.pumpAndSettle();

    expect(find.text('fallback@example.com'), findsOneWidget);
    expect(find.byKey(const Key('profile-display-name')), findsOneWidget);
  });
}
