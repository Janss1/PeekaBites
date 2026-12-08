import 'package:flutter_test/flutter_test.dart';
import 'package:peekabites_app/data/food_catalogue.dart';
import 'package:peekabites_app/data/food_label_matcher.dart';

CatalogueFood _food(String name, {int fdcId = 1}) => CatalogueFood(
  name: name,
  category: 'protein',
  fdcId: fdcId,
  dataSource: 'test',
  dataType: 'Foundation',
  usdaDescription: name,
  servingAmount: 100,
  servingUnit: 'g',
  caloriesPerServing: 100,
  proteinPerServing: 10,
  carbohydratesPerServing: 1,
  fatPerServing: 1,
  dietaryTags: const <String>{},
  allergens: const <String>{},
);

void main() {
  final foods = <CatalogueFood>[
    _food('White rice, cooked', fdcId: 1),
    _food('Brown rice, cooked', fdcId: 2),
    _food('Chicken breast, roasted', fdcId: 3),
    _food('Banana, raw', fdcId: 4),
    _food('Apple, raw', fdcId: 5),
    _food('Greek yogurt, plain nonfat', fdcId: 6),
  ];

  test('normalizes raw labels for display', () {
    expect(normalizeFoodLabel('white_rice'), 'White rice');
    expect(normalizeFoodLabel('  Mango   sticky rice. '), 'Mango sticky rice');
  });

  test('maps a simpler label to a descriptive catalogue food', () {
    expect(matchCatalogueFood(foods, 'Chicken breast')!.fdcId, 3);
    expect(matchCatalogueFood(foods, 'white rice')!.fdcId, 1);
    expect(matchCatalogueFood(foods, 'bananas')!.fdcId, 4);
    expect(matchCatalogueFood(foods, 'Greek yogurt')!.fdcId, 6);
  });

  test('does not force a poor match', () {
    expect(matchCatalogueFood(foods, 'Apple pie'), isNull);
    expect(matchCatalogueFood(foods, 'Mango sticky rice'), isNull);
  });
}
