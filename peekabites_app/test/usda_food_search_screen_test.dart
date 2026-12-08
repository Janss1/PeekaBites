import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:peekabites_app/data/food_item.dart';
import 'package:peekabites_app/data/usda_food_service.dart';
import 'package:peekabites_app/screens/usda_food_search_screen.dart';

Map<String, dynamic> _searchPayload() => {
  'foods': [
    {'fdcId': 100, 'description': 'Apple, raw', 'dataType': 'Foundation'},
    {
      'fdcId': 200,
      'description': 'Apple chips',
      'dataType': 'Branded',
      'brandName': 'Example Foods',
      'servingSize': 28,
      'servingSizeUnit': 'g',
    },
  ],
};

Map<String, dynamic> _detailsPayload() => {
  'fdcId': 100,
  'description': 'Apple, raw',
  'dataType': 'Foundation',
  'foodPortions': [
    {'gramWeight': 140, 'amount': 1, 'portionDescription': '1 medium'},
  ],
  'foodNutrients': [
    {
      'amount': 52,
      'nutrient': {'id': 1008, 'name': 'Energy', 'unitName': 'kcal'},
    },
    {
      'amount': 0.5,
      'nutrient': {'id': 1003, 'name': 'Protein', 'unitName': 'g'},
    },
    {
      'amount': 14,
      'nutrient': {
        'id': 1005,
        'name': 'Carbohydrate, by difference',
        'unitName': 'g',
      },
    },
    {
      'amount': 0.2,
      'nutrient': {'id': 1004, 'name': 'Total lipid (fat)', 'unitName': 'g'},
    },
  ],
};

MockClient _client({int failuresBeforeSuccess = 0}) {
  var searchCalls = 0;
  return MockClient((request) async {
    if (request.url.path.endsWith('/food/100')) {
      return http.Response(jsonEncode(_detailsPayload()), 200);
    }
    searchCalls++;
    if (searchCalls <= failuresBeforeSuccess) {
      return http.Response('server error', 500);
    }
    return http.Response(jsonEncode(_searchPayload()), 200);
  });
}

Widget _host(
  UsdaFoodService service, {
  ValueChanged<FoodItem?>? onResult,
  String? initialQuery,
}) {
  return MaterialApp(
    home: Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: ElevatedButton(
            onPressed: () async {
              final item = await Navigator.of(context).push<FoodItem>(
                MaterialPageRoute<FoodItem>(
                  builder: (_) => UsdaFoodSearchScreen(
                    foodService: service,
                    initialQuery: initialQuery,
                  ),
                ),
              );
              onResult?.call(item);
            },
            child: const Text('Open search'),
          ),
        ),
      ),
    ),
  );
}

Future<void> _openSearch(WidgetTester tester) async {
  await tester.tap(find.text('Open search'));
  await tester.pumpAndSettle();
}

void _useTallScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(1000, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _search(WidgetTester tester, String query) async {
  await tester.enterText(find.byKey(const Key('usda-search-field')), query);
  await tester.tap(find.byKey(const Key('usda-search-button')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('prefills and searches an initial query', (tester) async {
    _useTallScreen(tester);
    final service = UsdaFoodService(client: _client(), apiKey: 'test-key');
    addTearDown(service.close);

    await tester.pumpWidget(_host(service, initialQuery: 'apple'));
    await _openSearch(tester);

    expect(find.byKey(const Key('usda-search-field')), findsOneWidget);
    expect(find.text('Apple, raw'), findsWidgets);
  });

  testWidgets('search results filter and expand in place', (tester) async {
    _useTallScreen(tester);
    final service = UsdaFoodService(client: _client(), apiKey: 'test-key');
    addTearDown(service.close);

    await tester.pumpWidget(_host(service));
    await _openSearch(tester);

    expect(find.text('Find a food'), findsOneWidget);
    expect(find.text('Popular searches'), findsNothing);
    expect(find.text('FoodData Central'), findsNothing);

    await _search(tester, 'apple');

    expect(find.text('Apple, raw'), findsOneWidget);
    expect(find.text('Apple chips'), findsOneWidget);
    expect(
      find.textContaining('results · Source: USDA FoodData Central'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('usda-filter-Foundation')), findsOneWidget);
    expect(find.byKey(const Key('usda-filter-Branded')), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('usda-filter-Branded')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('usda-filter-Branded')));
    await tester.pumpAndSettle();

    expect(find.text('Apple chips'), findsOneWidget);
    expect(find.text('Apple, raw'), findsNothing);
    expect(find.text('Results (1 of 2)'), findsOneWidget);
  });

  testWidgets('loads details and returns the selected USDA food', (
    tester,
  ) async {
    _useTallScreen(tester);
    final service = UsdaFoodService(client: _client(), apiKey: 'test-key');
    addTearDown(service.close);
    FoodItem? selected;

    await tester.pumpWidget(
      _host(service, onResult: (item) => selected = item),
    );
    await _openSearch(tester);
    await _search(tester, 'apple');

    final result = find.byKey(const Key('usda-result-100'));
    await tester.ensureVisible(result);
    await tester.tap(result);
    await tester.pumpAndSettle();

    expect(find.text('Use this food'), findsOneWidget);
    expect(find.textContaining('Serving basis: 140 g'), findsOneWidget);

    await tester.tap(find.byKey(const Key('usda-add')));
    await tester.pumpAndSettle();

    expect(selected, isNotNull);
    expect(selected!.name, 'Apple, raw');
    expect(selected!.nutritionSource, NutritionSource.usda);
    expect(selected!.fdcId, 100);
    expect(selected!.caloriesPerServing, closeTo(72.8, 0.001));
  });

  testWidgets('manual values can be returned from the search screen', (
    tester,
  ) async {
    _useTallScreen(tester);
    final service = UsdaFoodService(client: _client(), apiKey: 'test-key');
    addTearDown(service.close);
    FoodItem? selected;

    await tester.pumpWidget(
      _host(service, onResult: (item) => selected = item),
    );
    await _openSearch(tester);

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

    expect(selected, isNotNull);
    expect(selected!.name, 'Rice');
    expect(selected!.nutritionSource, NutritionSource.userEntered);
    expect(selected!.caloriesPerServing, 200);
  });

  testWidgets('shows a search error and retries', (tester) async {
    _useTallScreen(tester);
    final service = UsdaFoodService(
      client: _client(failuresBeforeSuccess: 1),
      apiKey: 'test-key',
    );
    addTearDown(service.close);

    await tester.pumpWidget(_host(service));
    await _openSearch(tester);
    await _search(tester, 'apple');

    expect(find.textContaining('HTTP 500'), findsOneWidget);
    final retry = find.byKey(const Key('usda-search-retry'));
    await tester.ensureVisible(retry);
    await tester.pumpAndSettle();
    await tester.tap(retry);
    await tester.pumpAndSettle();

    expect(find.text('Apple, raw'), findsOneWidget);
  });
}
