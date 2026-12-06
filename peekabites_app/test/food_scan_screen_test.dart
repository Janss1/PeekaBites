import 'dart:typed_data';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:peekabites_app/data/food_item.dart';
import 'package:peekabites_app/data/food_recognition_service.dart';
import 'package:peekabites_app/data/meal_repository.dart';
import 'package:peekabites_app/data/usda_food_service.dart';
import 'package:peekabites_app/screens/food_scan_screen.dart';

class _RecognitionService implements FoodRecognitionService {
  @override
  Future<List<FoodItem>> analyze({
    required Uint8List imageBytes,
    required String mimeType,
  }) async => const [];
}

void main() {
  testWidgets('manual entry remains available for a single-item meal', (
    tester,
  ) async {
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

    expect(find.text('Choose or take a photo'), findsOneWidget);
    expect(find.text('Search USDA foods'), findsOneWidget);
    expect(find.text('Add food manually instead'), findsOneWidget);

    await tester.tap(find.text('Add food manually instead'));
    await tester.pumpAndSettle();

    const values = ['Rice', '200', '4', '44', '1'];
    for (var index = 0; index < values.length; index++) {
      final field = find.byType(TextFormField).at(index);
      await tester.ensureVisible(field);
      await tester.enterText(field, values[index]);
    }
    await tester.tap(find.widgetWithText(FilledButton, 'Add food'));
    await tester.pumpAndSettle();

    await tester.drag(find.byType(ListView), const Offset(0, -1000));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'This meal supports one food item. Remove it to choose another.',
      ),
      findsOneWidget,
    );
    expect(find.text('Search USDA foods'), findsNothing);
    expect(find.text('Add food manually'), findsNothing);
    expect(find.byTooltip('Edit food name'), findsOneWidget);
    expect(find.byTooltip('Edit nutrition'), findsOneWidget);
    expect(find.byTooltip('Remove food'), findsOneWidget);

    final removeFood = find.byTooltip('Remove food');
    await tester.ensureVisible(removeFood);
    await tester.pumpAndSettle();
    await tester.tap(removeFood);
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, 1000));
    await tester.pumpAndSettle();
    expect(find.text('Search USDA foods'), findsOneWidget);
    expect(find.text('Add food manually instead'), findsOneWidget);
  });
}
