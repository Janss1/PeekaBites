# peekabites_app

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

## Features

- Email/password sign-in and registration.
- Dashboard with today’s nutrition totals and recent meals.
- Photo-based or manual single-item meal logging.
- Meal history with date and category filters, plus one-item meal editing.
- Profile and food preferences (diet and allergens).
- Food recommendations from a curated USDA FoodData Central catalogue.
- Nearby restaurant, café, and fast-food search using OpenStreetMap data.

## Data sources and attribution

- Food recommendations use a bundled catalogue in
  `assets/food_catalogue.json`. Nutrition values are per 100 g from the USDA
  FoodData Central Foundation Foods (2026-10-29) and SR Legacy (2018-04)
  datasets. USDA FoodData Central data is public domain.
- Restaurant search uses the public Overpass API to query OpenStreetMap.
  Restaurant data © OpenStreetMap contributors, available under the Open
  Database License (ODbL). Results may be incomplete or out of date.
- The app requests approximate location permission only when the user taps
  “Find restaurants near me”. The location is sent to Overpass for that query
  and is not stored by PeekaBites.
- Allergen tags are a guide, not a guarantee. Users should check ingredients
  and labels themselves.

The Overpass endpoint can be overridden at build time if the public endpoint
is unavailable:

```shell
flutter run --dart-define=OVERPASS_ENDPOINT=https://example.org/api/interpreter
```

## USDA FoodData Central

Food search uses the USDA FoodData Central API. A FoodData Central API key is
built in for this app. To use a different key without editing source, pass it
at build time:

```shell
flutter run --dart-define=USDA_API_KEY=<your-fooddata-central-key>
```

Keys can be created at <https://fdc.nal.usda.gov/api-key-signup.html>. Do not
share a personal key publicly.

## Firebase AI Logic and App Check

The photo analysis feature uses Firebase AI Logic. Firebase has enforced
App Check for Firebase AI Logic since November 2, 2026. A request without a
valid App Check token fails with:

```text
403 ... App attestation failed
```

For local debug builds, the app uses the Android App Check debug provider.
The debug token must be registered before AI requests succeed:

1. Run the app on an Android device or emulator and look in logcat for a line
   like `Enter this debug secret into the allow list in the Firebase Console`.
2. In the Firebase Console, open **Security > App Check > Apps**, open the
   overflow menu for the Android app, and choose **Manage debug tokens**.
3. Register the token from logcat, then restart the app.

Alternatively, create a debug token in the Firebase Console and pass it
directly (this also lets you use the debug provider in a release build during
local testing):

```shell
flutter run --dart-define=APP_CHECK_DEBUG_TOKEN=<registered-debug-token>
```

Use `--dart-define=APP_CHECK_DEBUG_PROVIDER=true` to force the debug provider
when running a non-debug build. Never ship a release build that uses the debug
provider or a debug token. Production builds should use Play Integrity and the
app should be distributed through Google Play.

If replay protection is enabled for Firebase AI Logic, the app requests
limited-use App Check tokens so requests remain valid.

## Firestore rules tests

The rules test script uses the locally pinned Firebase CLI and the Firestore
emulator on port 8180. It targets the `demo-peekabites` demo project and does
not write to production Firebase. Install Node.js 24 and JDK 21 or newer, and
make the JDK available through `JAVA_HOME` and `PATH`.

From `peekabites_app/functions`, install dependencies and run the tests:

```shell
npm ci
npm run test:firestore-rules
```
