import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:peekabites_app/data/auth_repository.dart';
import 'package:peekabites_app/main.dart';

class _FakeAuthRepository implements AuthRepository {
  int registerCalls = 0;

  @override
  Stream<AuthUser?> get authStateChanges => Stream<AuthUser?>.value(null);

  @override
  Future<void> register({
    required String email,
    required String password,
  }) async {
    registerCalls++;
  }

  @override
  Future<void> signIn({
    required String email,
    required String password,
  }) async {}

  @override
  Future<void> signOut() async {}
}

void main() {
  testWidgets('login form validates email and password', (tester) async {
    await tester.pumpWidget(MyApp(authRepository: _FakeAuthRepository()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Log in'));
    await tester.pumpAndSettle();

    expect(find.text('Email is required.'), findsOneWidget);
    expect(find.text('Password is required.'), findsOneWidget);
  });

  testWidgets('registration passwords can be shown and hidden', (tester) async {
    await tester.pumpWidget(MyApp(authRepository: _FakeAuthRepository()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Create an account'));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('register-password-visibility')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('register-confirm-password-visibility')),
      findsOneWidget,
    );
    expect(find.byTooltip('Show password'), findsNWidgets(2));

    await tester.tap(find.byKey(const Key('register-password-visibility')));
    await tester.pumpAndSettle();

    expect(find.byTooltip('Hide password'), findsOneWidget);
    expect(find.byTooltip('Show password'), findsOneWidget);
  });

  testWidgets('registration validates input before creating an account', (
    tester,
  ) async {
    final repository = _FakeAuthRepository();
    await tester.pumpWidget(MyApp(authRepository: repository));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Create an account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Register'));
    await tester.pumpAndSettle();

    expect(find.text('Email is required.'), findsOneWidget);
    expect(find.text('Password is required.'), findsOneWidget);
    expect(find.text('Please confirm your password.'), findsOneWidget);
    expect(repository.registerCalls, 0);
  });
}
