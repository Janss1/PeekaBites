import 'dart:typed_data';

import 'food_catalogue_service.dart';
import 'food_classifier.dart';
import 'food_item.dart';
import 'food_label_matcher.dart';
import 'usda_food_service.dart';

/// The outcome of scanning one photo.
class FoodRecognitionResult {
  const FoodRecognitionResult({
    required this.predictions,
    this.item,
    this.confidence = 0,
  });

  /// Distinct labels ordered from most to least confident.
  final List<FoodPrediction> predictions;

  /// The resolved nutrition item for the top label, when one was found.
  final FoodItem? item;

  final double confidence;

  bool get hasPredictions => predictions.isNotEmpty;

  String? get topLabel => predictions.isEmpty ? null : predictions.first.label;
}

/// Orchestrates the on-device classifier and nutrition lookup.
///
/// A scan never talks to a generative model. The classifier produces a label,
/// the bundled food catalogue is checked first, and USDA FoodData Central is
/// used only when the catalogue has no confident match.
class FoodRecognitionService {
  FoodRecognitionService({
    FoodClassifier? classifier,
    FoodCatalogueService? catalogueService,
    UsdaFoodService? usdaFoodService,
  }) : _classifier = classifier ?? LiteRtFoodClassifier(),
       _catalogueService = catalogueService ?? FoodCatalogueService(),
       _usdaFoodService = usdaFoodService ?? UsdaFoodService(),
       _ownsUsdaFoodService = usdaFoodService == null;

  /// Predictions below this confidence are treated as "no food found".
  static const minimumConfidence = 0.15;

  /// Predictions below this confidence show alternative labels in the UI.
  static const lowConfidenceThreshold = 0.55;

  static const maxAlternatives = 3;

  final FoodClassifier _classifier;
  final FoodCatalogueService _catalogueService;
  final UsdaFoodService _usdaFoodService;
  final bool _ownsUsdaFoodService;

  Future<FoodRecognitionResult> recognize({
    required Uint8List imageBytes,
  }) async {
    final raw = await _classifier.classify(
      imageBytes,
      limit: maxAlternatives + 3,
    );
    final predictions = _distinct(raw);
    if (predictions.isEmpty) {
      return const FoodRecognitionResult(predictions: <FoodPrediction>[]);
    }

    final top = predictions.first;
    final visible = predictions.take(maxAlternatives).toList(growable: false);
    if (top.confidence < minimumConfidence) {
      return FoodRecognitionResult(
        predictions: visible,
        confidence: top.confidence,
      );
    }

    final item = await resolveLabel(top.label);
    return FoodRecognitionResult(
      predictions: visible,
      item: item,
      confidence: top.confidence,
    );
  }

  /// Resolves a label against the local catalogue, then USDA.
  Future<FoodItem?> resolveLabel(String label) async {
    final displayLabel = normalizeFoodLabel(label);
    if (displayLabel.isEmpty) return null;

    try {
      final catalogue = await _catalogueService.load();
      final match = matchCatalogueFood(catalogue.foods, displayLabel);
      if (match != null) {
        return match.toFoodItem().copyWith(name: displayLabel);
      }
    } on Exception {
      // A missing or malformed catalogue should not stop the USDA fallback.
    }

    try {
      final results = await _usdaFoodService.searchFoods(displayLabel);
      for (final result in results.take(3)) {
        try {
          final details = await _usdaFoodService.getFoodDetails(result.fdcId);
          if (!details.hasCompleteNutrition) continue;
          return details.toFoodItem(name: displayLabel);
        } on Exception {
          continue;
        }
      }
    } on Exception {
      return null;
    }
    return null;
  }

  Iterable<FoodPrediction> _distinct(List<FoodPrediction> raw) sync* {
    final seen = <String>{};
    for (final prediction in raw) {
      final label = normalizeFoodLabel(prediction.label);
      if (label.isEmpty || label.startsWith('/')) continue;
      if (label.toLowerCase().contains('background')) continue;
      if (!seen.add(label.toLowerCase())) continue;
      yield FoodPrediction(label: label, confidence: prediction.confidence);
    }
  }

  Future<void> close() async {
    await _classifier.close();
    if (_ownsUsdaFoodService) _usdaFoodService.close();
  }
}
