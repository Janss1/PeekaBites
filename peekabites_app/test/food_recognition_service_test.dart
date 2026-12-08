import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:peekabites_app/data/food_classifier.dart';
import 'package:peekabites_app/data/food_item.dart';
import 'package:peekabites_app/data/food_recognition_service.dart';
import 'package:peekabites_app/data/usda_food_service.dart';

class _FakeClassifier implements FoodClassifier {
  _FakeClassifier(this.predictions);

  final List<FoodPrediction> predictions;

  @override
  Future<List<FoodPrediction>> classify(
    Uint8List imageBytes, {
    int limit = 5,
  }) async => predictions.take(limit).toList(growable: false);

  @override
  Future<void> close() async {}
}

MockClient mockUsdaClient() => MockClient((request) async {
  if (request.method == 'POST') {
    return http.Response(
      jsonEncode({
        'foods': [
          {
            'fdcId': 500,
            'description': 'Mango sticky rice',
            'dataType': 'Foundation',
          },
        ],
      }),
      200,
    );
  }
  return http.Response(
    jsonEncode({
      'fdcId': 500,
      'description': 'Mango sticky rice',
      'dataType': 'Foundation',
      'foodNutrients': [
        {
          'nutrient': {'id': 1008, 'unitName': 'kcal'},
          'amount': 180,
        },
        {
          'nutrient': {'id': 1003, 'unitName': 'g'},
          'amount': 3,
        },
        {
          'nutrient': {'id': 1005, 'unitName': 'g'},
          'amount': 38,
        },
        {
          'nutrient': {'id': 1004, 'unitName': 'g'},
          'amount': 4,
        },
      ],
    }),
    200,
  );
});

FoodRecognitionService _service(
  List<FoodPrediction> predictions, {
  http.Client? client,
}) => FoodRecognitionService(
  classifier: _FakeClassifier(predictions),
  usdaFoodService: UsdaFoodService(client: client ?? mockUsdaClient()),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('resolves a classifier label against the bundled catalogue', () async {
    final result = await _service(const [
      FoodPrediction(label: 'white_rice', confidence: 0.92),
      FoodPrediction(label: 'Fried rice', confidence: 0.04),
    ]).recognize(imageBytes: Uint8List(1));

    expect(result.topLabel, 'White rice');
    expect(result.item, isNotNull);
    expect(result.item!.name, 'White rice');
    expect(result.item!.nutritionSource, NutritionSource.usda);
    expect(result.item!.fdcId, isNotNull);
    expect(result.predictions, hasLength(2));
  });

  test('falls back to USDA when the catalogue has no match', () async {
    final client = mockUsdaClient();
    addTearDown(client.close);
    final result = await _service(const [
      FoodPrediction(label: 'Mango sticky rice', confidence: 0.7),
    ], client: client).recognize(imageBytes: Uint8List(1));

    expect(result.item, isNotNull);
    expect(result.item!.name, 'Mango sticky rice');
    expect(result.item!.fdcId, 500);
    expect(result.item!.usdaDescription, 'Mango sticky rice');
  });

  test('treats very low confidence as no food', () async {
    final result = await _service(const [
      FoodPrediction(label: 'White rice', confidence: 0.1),
      FoodPrediction(label: 'Fried rice', confidence: 0.09),
    ]).recognize(imageBytes: Uint8List(1));

    expect(result.item, isNull);
    expect(result.predictions, hasLength(2));
  });

  test('drops backgrounds and duplicate labels', () async {
    final result = await _service(const [
      FoodPrediction(label: 'Background', confidence: 0.9),
      FoodPrediction(label: '/g/11b8_rxx4d', confidence: 0.85),
      FoodPrediction(label: 'White rice', confidence: 0.8),
      FoodPrediction(label: 'white_rice', confidence: 0.7),
    ]).recognize(imageBytes: Uint8List(1));

    expect(result.predictions, hasLength(1));
    expect(result.topLabel, 'White rice');
  });
}
