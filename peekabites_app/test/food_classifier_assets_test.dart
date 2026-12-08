import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:peekabites_app/data/food_classifier.dart';

void main() {
  testWidgets('bundled food model and labels are registered', (tester) async {
    final labels = (await rootBundle.loadString(
      LiteRtFoodClassifier.defaultLabelsAsset,
    )).split(RegExp(r'\r?\n')).where((label) => label.trim().isNotEmpty);

    expect(labels, hasLength(2024));
    expect(labels.first, '__background__');

    final model = await rootBundle.load(LiteRtFoodClassifier.defaultModelAsset);
    expect(model.lengthInBytes, greaterThan(20 * 1024 * 1024));
  });
}
