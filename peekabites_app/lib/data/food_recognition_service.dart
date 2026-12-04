import 'dart:convert';
import 'dart:typed_data';

import 'package:firebase_ai/firebase_ai.dart';

import 'food_item.dart';

class FoodRecognitionService {
  FoodRecognitionService({GenerativeModel? model})
    : _model =
          model ??
          FirebaseAI.googleAI().generativeModel(
            model: 'gemini-3.5-flash-lite',
            generationConfig: GenerationConfig(
              responseMimeType: 'application/json',
              responseSchema: _responseSchema,
              temperature: 0.1,
            ),
          );

  final GenerativeModel _model;

  static final Schema _responseSchema = Schema.object(
    properties: {
      'items': Schema.array(
        items: Schema.object(
          properties: {
            'name': Schema.string(),
            'servingAmount': Schema.number(minimum: 0.01),
            'servingUnit': Schema.string(),
            'calories': Schema.number(minimum: 0),
            'protein': Schema.number(minimum: 0),
            'carbohydrates': Schema.number(minimum: 0),
            'fat': Schema.number(minimum: 0),
          },
        ),
      ),
    },
  );

  Future<List<FoodItem>> analyze({
    required Uint8List imageBytes,
    required String mimeType,
  }) async {
    final response = await _model.generateContent([
      Content.multi([
        TextPart(
          'Identify every visible food item in this image. Return only the '
          'requested JSON object. Estimate one realistic serving for each '
          'item, its amount and unit, and calories, protein, carbohydrates, '
          'and fat for that serving. Nutritional values must be estimates '
          'based on the visible food; do not imply database verification. '
          'If no food is visible, return {"items": []}.',
        ),
        InlineDataPart(mimeType, imageBytes),
      ]),
    ]);

    final text = response.text;
    if (text == null || text.trim().isEmpty) {
      throw const FormatException('The AI returned an empty response.');
    }
    return parseResponse(text);
  }

  static List<FoodItem> parseResponse(String response) {
    final decoded = jsonDecode(response);
    if (decoded is! Map<String, dynamic> || decoded['items'] is! List) {
      throw const FormatException('The AI response has an invalid structure.');
    }
    final values = decoded['items']! as List<dynamic>;
    if (values.length > 30) {
      throw const FormatException('The AI response contains too many items.');
    }
    return values
        .map((value) {
          if (value is! Map) {
            throw const FormatException(
              'A food item has an invalid structure.',
            );
          }
          return FoodItem.fromAnalysis(value);
        })
        .toList(growable: true);
  }
}
