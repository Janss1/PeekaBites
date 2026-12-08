import 'dart:typed_data';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:peekabites_app/data/food_classifier.dart';
import 'package:peekabites_app/data/food_item.dart';
import 'package:peekabites_app/data/food_recognition_service.dart';
import 'package:peekabites_app/data/meal_repository.dart';
import 'package:peekabites_app/data/usda_food_service.dart';
import 'package:peekabites_app/screens/food_scan_screen.dart';

class _RecognitionService implements FoodRecognitionService {
  @override
  Future<FoodRecognitionResult> recognize({
    required Uint8List imageBytes,
  }) async => const FoodRecognitionResult(predictions: <FoodPrediction>[]);

  @override
  Future<FoodItem?> resolveLabel(String label) async => null;

  @override
  Future<void> close() async {}
}

void main() {
  testWidgets('manual entry lives inside the food search flow', (tester) async {
    final client = MockClient((_) async => http.Response('', 500));
    addTearDown(client.close);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FoodScanScreen(
            userId: 'user-1',
            recognitionService: _RecognitionService(),
            mealRepository: MealRepository(firestore: FakeFirebaseFirestore()),
            usdaFoodService: UsdaFoodService(client: client),
          ),
        ),
      ),
    );

    expect(find.text('Add a photo'), findsOneWidget);
    expect(find.text('Search for a food instead'), findsOneWidget);
    expect(find.text('Add food manually instead'), findsNothing);
    expect(find.text('Search USDA foods'), findsNothing);

    await tester.tap(find.text('Search for a food instead'));
    await tester.pumpAndSettle();

    expect(find.text('Find a food'), findsOneWidget);
    await tester.tap(find.byKey(const Key('usda-add-own-values')));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('manual-food-name')), 'Rice');
    await tester.enterText(
      find.byKey(const Key('manual-food-calories')),
      '200',
    );
    await tester.enterText(find.byKey(const Key('manual-food-protein')), '4');
    await tester.enterText(
      find.byKey(const Key('manual-food-carbohydrates')),
      '44',
    );
    await tester.enterText(find.byKey(const Key('manual-food-fat')), '1');
    await tester.tap(find.widgetWithText(FilledButton, 'Add food'));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'This meal supports one food item. Remove it to choose another.',
      ),
      findsOneWidget,
    );
    expect(find.text('Save meal'), findsOneWidget);
    expect(find.byTooltip('Edit food name'), findsOneWidget);
    expect(find.byTooltip('Edit nutrition'), findsOneWidget);
    expect(find.byTooltip('Remove food'), findsOneWidget);

    final removeFood = find.byTooltip('Remove food');
    await tester.ensureVisible(removeFood);
    await tester.pumpAndSettle();
    await tester.tap(removeFood);
    await tester.pumpAndSettle();
    expect(find.text('Search for a food instead'), findsOneWidget);
  });
}
