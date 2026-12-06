import 'dart:convert';
import 'dart:typed_data';

import 'package:firebase_ai/firebase_ai.dart';

import 'food_item.dart';

class FoodRecognitionService {
  FoodRecognitionService({GenerativeModel? model})
    : _model =
          model ??
          FirebaseAI.googleAI(
            // Required if App Check replay protection is enabled for
            // Firebase AI Logic.
            useLimitedUseAppCheckTokens: true,
          ).generativeModel(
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
        maxItems: 1,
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
          'Identify one primary food item in this image for the user to '
          'review. If multiple foods are visible, choose the most prominent '
          'one and return exactly one item. If no food is visible, return an '
          'empty items array. Return only the requested JSON object. Estimate '
          'one realistic '
          'serving, its amount and unit, and calories, protein, carbohydrates, '
          'and fat for that serving. These are estimates based on the visible '
          'food, not objectively verified values.',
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
    if (values.isEmpty) return [];
    if (values.length != 1) {
      throw const FormatException(
        'The AI response must contain at most one food item.',
      );
    }

    final value = values.single;
    if (value is! Map) {
      throw const FormatException('A food item has an invalid structure.');
    }
    return [FoodItem.fromAnalysis(value)];
  }
}
