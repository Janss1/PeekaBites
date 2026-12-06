import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart'
    show debugPrint, defaultTargetPlatform, kDebugMode, kIsWeb, TargetPlatform;
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_app_check/firebase_app_check.dart';

import 'data/auth_repository.dart';
import 'firebase_options.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await _activateAppCheck();

  runApp(const MyApp());
}

Future<void> _activateAppCheck() async {
  if (kIsWeb) {
    const recaptchaSiteKey = String.fromEnvironment(
      'FIREBASE_APP_CHECK_RECAPTCHA_V3_SITE_KEY',
    );
    if (recaptchaSiteKey.isEmpty) {
      throw StateError(
        'Set FIREBASE_APP_CHECK_RECAPTCHA_V3_SITE_KEY with --dart-define '
        'before running PeekaBites on the web.',
      );
    }
    await FirebaseAppCheck.instance.activate(
      providerWeb: ReCaptchaV3Provider(recaptchaSiteKey),
    );
    return;
  }

  if (defaultTargetPlatform != TargetPlatform.android) return;

  // Firebase AI Logic has App Check enforced since November 2026. Debug
  // builds must use the debug provider, and that provider's token must be
  // registered in Firebase Console > App Check > Apps > Manage debug tokens.
  const debugToken = String.fromEnvironment('APP_CHECK_DEBUG_TOKEN');
  const forceDebugProvider = bool.fromEnvironment('APP_CHECK_DEBUG_PROVIDER');
  final useDebugProvider =
      kDebugMode || forceDebugProvider || debugToken.isNotEmpty;

  try {
    await FirebaseAppCheck.instance.activate(
      providerAndroid: useDebugProvider
          ? AndroidDebugProvider(
              debugToken: debugToken.isEmpty ? null : debugToken,
            )
          : const AndroidPlayIntegrityProvider(),
    );

    if (useDebugProvider) {
      debugPrint(
        'App Check: Android debug provider active. If Firebase AI requests '
        'fail with 403 "App attestation failed", register this build\'s '
        'debug token in Firebase Console > App Check > Apps > Manage debug '
        'tokens. The native token is also printed in logcat as "Enter this '
        'debug secret into the allow list...". You can instead rebuild with '
        '--dart-define=APP_CHECK_DEBUG_TOKEN=<token>.',
      );
      // Trigger token creation so the debug secret is logged early.
      unawaited(
        FirebaseAppCheck.instance.getToken().catchError((Object error) {
          debugPrint('App Check token request failed: $error');
          return null;
        }),
      );
    }
  } on Exception catch (error) {
    debugPrint('App Check activation failed: $error');
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key, this.authRepository});

  final AuthRepository? authRepository;

  @override
  Widget build(BuildContext context) {
    final repository = authRepository ?? FirebaseAuthRepository();

    return MaterialApp(
      title: 'PeekaBites',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF16425B)),
      ),
      home: _AuthGate(authRepository: repository),
    );
  }
}

class _AuthGate extends StatelessWidget {
  const _AuthGate({required this.authRepository});

  final AuthRepository authRepository;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AuthUser?>(
      stream: authRepository.authStateChanges,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Scaffold(
            body: Center(child: Text('Unable to check your sign-in status.')),
          );
        }
        if (!snapshot.hasData &&
            snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final user = snapshot.data;
        if (user == null) {
          return LoginScreen(authRepository: authRepository);
        }
        return HomeScreen(authRepository: authRepository, user: user);
      },
    );
  }
}
