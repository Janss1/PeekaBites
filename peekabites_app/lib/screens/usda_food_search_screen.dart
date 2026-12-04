import 'package:material_ui/material_ui.dart';

import '../data/usda_food.dart';
import '../data/usda_food_service.dart';

class UsdaFoodSearchScreen extends StatefulWidget {
  const UsdaFoodSearchScreen({super.key, required this.foodService});

  final UsdaFoodService foodService;

  @override
  State<UsdaFoodSearchScreen> createState() => _UsdaFoodSearchScreenState();
}

class _UsdaFoodSearchScreenState extends State<UsdaFoodSearchScreen> {
  final _queryController = TextEditingController();
  List<UsdaFoodSearchResult> _results = [];
  UsdaFoodSearchResult? _selectedResult;
  UsdaFoodDetails? _selectedDetails;
  double _selectedServings = 1;
  String? _searchError;
  String? _detailsError;
  bool _hasSearched = false;
  bool _isSearching = false;
  bool _isLoadingDetails = false;

  @override
  void dispose() {
    _queryController.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final query = _queryController.text.trim();
    if (query.isEmpty) {
      setState(() {
        _hasSearched = true;
        _results = [];
        _searchError = 'Enter a food name to search.';
      });
      return;
    }

    setState(() {
      _isSearching = true;
      _hasSearched = true;
      _searchError = null;
      _detailsError = null;
      _selectedResult = null;
      _selectedDetails = null;
    });
    try {
      final results = await widget.foodService.searchFoods(query);
      if (mounted) setState(() => _results = results);
    } on UsdaFoodServiceException catch (error) {
      if (mounted) {
        setState(() {
          _results = [];
          _searchError = error.message;
        });
      }
    } on Exception catch (error) {
      if (mounted) {
        setState(() {
          _results = [];
          _searchError = 'USDA search failed: $error';
        });
      }
    } finally {
      if (mounted) setState(() => _isSearching = false);
    }
  }

  Future<void> _selectFood(UsdaFoodSearchResult result) async {
    setState(() {
      _selectedResult = result;
      _selectedDetails = null;
      _selectedServings = 1;
      _detailsError = null;
      _isLoadingDetails = true;
    });
    try {
      final details = await widget.foodService.getFoodDetails(result.fdcId);
      if (mounted) setState(() => _selectedDetails = details);
    } on UsdaFoodServiceException catch (error) {
      if (mounted) setState(() => _detailsError = error.message);
    } on Exception catch (error) {
      if (mounted) setState(() => _detailsError = 'USDA lookup failed: $error');
    } finally {
      if (mounted) setState(() => _isLoadingDetails = false);
    }
  }

  Future<void> _addSelectedFood() async {
    final details = _selectedDetails;
    if (details == null) return;
    if (details.hasCompleteNutrition) {
      Navigator.pop(
        context,
        details.toFoodItem().copyWith(servings: _selectedServings),
      );
      return;
    }

    final values = await showDialog<_MissingNutrients>(
      context: context,
      builder: (context) =>
          _MissingNutrientsDialog(nutrition: details.nutrition),
    );
    if (values == null || !mounted) return;
    try {
      Navigator.pop(
        context,
        details
            .toFoodItem(
              caloriesPerServing: values.calories,
              proteinPerServing: values.protein,
              carbohydratesPerServing: values.carbohydrates,
              fatPerServing: values.fat,
              userSuppliedMissingNutrition: true,
            )
            .copyWith(servings: _selectedServings),
      );
    } on StateError catch (error) {
      setState(() => _detailsError = error.message);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Search USDA foods')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          'FoodData Central',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 4),
        const Text(
          'Search USDA records. USDA values are shown separately from AI '
          'estimates and manual entries.',
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _queryController,
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => _search(),
          decoration: InputDecoration(
            labelText: 'Food name',
            hintText: 'e.g. apple or cheddar cheese',
            border: const OutlineInputBorder(),
            prefixIcon: const Icon(Icons.search),
            suffixIcon: IconButton(
              tooltip: 'Clear search',
              onPressed: () {
                _queryController.clear();
                setState(() {
                  _results = [];
                  _hasSearched = false;
                  _searchError = null;
                  _selectedResult = null;
                  _selectedDetails = null;
                });
              },
              icon: const Icon(Icons.clear),
            ),
          ),
        ),
        const SizedBox(height: 10),
        FilledButton.icon(
          onPressed: _isSearching ? null : _search,
          icon: _isSearching
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.search),
          label: Text(_isSearching ? 'Searching…' : 'Search foods'),
        ),
        if (_isSearching) ...[
          const SizedBox(height: 12),
          const LinearProgressIndicator(),
        ],
        if (_searchError != null) ...[
          const SizedBox(height: 12),
          _SearchMessage(message: _searchError!, isError: true),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _isSearching ? null : _search,
            icon: const Icon(Icons.refresh),
            label: const Text('Retry search'),
          ),
        ],
        if (_hasSearched && !_isSearching && _searchError == null)
          if (_results.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 18),
              child: _SearchMessage(
                message: 'No matching foods found. Try a different name.',
              ),
            )
          else
            ..._groupedResults(),
        if (_selectedResult != null) ...[
          const SizedBox(height: 18),
          if (_isLoadingDetails) ...[
            const LinearProgressIndicator(),
            const SizedBox(height: 8),
            const Text('Loading USDA nutrition details…'),
          ],
          if (_detailsError != null) ...[
            _SearchMessage(message: _detailsError!, isError: true),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _isLoadingDetails
                  ? null
                  : () => _selectFood(_selectedResult!),
              icon: const Icon(Icons.refresh),
              label: const Text('Retry details'),
            ),
          ],
          if (_selectedDetails case final details?)
            _DetailsCard(
              details: details,
              servings: _selectedServings,
              onServingsChanged: (servings) {
                setState(() => _selectedServings = servings);
              },
              onAdd: _addSelectedFood,
            ),
        ],
        const SizedBox(height: 14),
        const _SearchMessage(
          message:
              'USDA DEMO_KEY is shared and rate-limited (30 requests per IP '
              'per hour and 50 per day). This client-side demo setup is for '
              'development, not production.',
        ),
      ],
    ),
  );

  List<Widget> _groupedResults() {
    const priority = ['Foundation', 'SR Legacy', 'Survey (FNDDS)', 'Branded'];
    final groups = <String, List<UsdaFoodSearchResult>>{};
    for (final result in _results) {
      groups.putIfAbsent(result.dataType, () => []).add(result);
    }
    final orderedTypes = <String>[
      ...priority.where(groups.containsKey),
      ...groups.keys.where((type) => !priority.contains(type)),
    ];

    return [
      const SizedBox(height: 18),
      Text(
        'Results (${_results.length})',
        style: Theme.of(context).textTheme.titleLarge,
      ),
      for (final dataType in orderedTypes) ...[
        const SizedBox(height: 12),
        Text(dataType, style: Theme.of(context).textTheme.titleMedium),
        ...groups[dataType]!.map((result) {
          final brand = result.brandName ?? result.brandOwner;
          final serving = result.servingSize == null
              ? null
              : 'Serving ${_format(result.servingSize!)} '
                        '${result.servingSizeUnit ?? ''}'
                    .trim();
          return Card(
            child: ListTile(
              selected: _selectedResult?.fdcId == result.fdcId,
              title: Text(result.description),
              subtitle: Text(
                [
                  brand,
                  serving,
                  'FDC ${result.fdcId}',
                ].whereType<String>().join(' · '),
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _selectFood(result),
            ),
          );
        }),
      ],
    ];
  }
}

class _DetailsCard extends StatelessWidget {
  const _DetailsCard({
    required this.details,
    required this.servings,
    required this.onServingsChanged,
    required this.onAdd,
  });

  final UsdaFoodDetails details;
  final double servings;
  final ValueChanged<double> onServingsChanged;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final basis = switch (details.nutritionBasis) {
      UsdaNutritionBasis.brandedLabelServing => 'manufacturer label serving',
      UsdaNutritionBasis.per100Grams => 'per 100 g',
      UsdaNutritionBasis.foodPortion => 'USDA food portion',
    };
    final brand = details.brandName ?? details.brandOwner;
    return Card(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              details.description,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 4),
            Text(
              [
                details.dataType,
                brand,
                'FDC ${details.fdcId}',
              ].whereType<String>().join(' · '),
            ),
            const SizedBox(height: 8),
            Text(
              'Serving basis: ${_format(details.servingAmount)} '
              '${details.servingUnit} ($basis)',
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Text('Quantity'),
                IconButton(
                  tooltip: 'Remove half a serving',
                  onPressed: servings <= 0.5
                      ? null
                      : () => onServingsChanged(servings - 0.5),
                  icon: const Icon(Icons.remove_circle_outline),
                ),
                Text(_format(servings)),
                IconButton(
                  tooltip: 'Add half a serving',
                  onPressed: servings >= 50
                      ? null
                      : () => onServingsChanged(servings + 0.5),
                  icon: const Icon(Icons.add_circle_outline),
                ),
              ],
            ),
            _NutrientRow(
              label: 'Calories',
              value: _scaled(details.nutrition.calories, servings),
              unit: 'kcal',
            ),
            _NutrientRow(
              label: 'Protein',
              value: _scaled(details.nutrition.protein, servings),
              unit: 'g',
            ),
            _NutrientRow(
              label: 'Carbohydrates',
              value: _scaled(details.nutrition.carbohydrates, servings),
              unit: 'g',
            ),
            _NutrientRow(
              label: 'Fat',
              value: _scaled(details.nutrition.fat, servings),
              unit: 'g',
            ),
            if (!details.hasCompleteNutrition) ...[
              const SizedBox(height: 8),
              const Text(
                'Some USDA nutrients are unavailable. You can enter the '
                'missing values before adding; they will be labeled as '
                'user-corrected and retain this USDA record reference.',
              ),
            ],
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.add),
              label: Text(
                details.hasCompleteNutrition
                    ? 'Add USDA food'
                    : 'Complete missing nutrition and add',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NutrientRow extends StatelessWidget {
  const _NutrientRow({
    required this.label,
    required this.value,
    required this.unit,
  });

  final String label;
  final double? value;
  final String unit;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        Expanded(child: Text(label)),
        Text(value == null ? 'Unavailable' : '${_format(value!)} $unit'),
      ],
    ),
  );
}

class _SearchMessage extends StatelessWidget {
  const _SearchMessage({required this.message, this.isError = false});

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: isError
          ? Theme.of(context).colorScheme.errorContainer
          : Theme.of(context).colorScheme.secondaryContainer,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Text(message),
  );
}

class _MissingNutrients {
  const _MissingNutrients({
    required this.calories,
    required this.protein,
    required this.carbohydrates,
    required this.fat,
  });

  final double calories;
  final double protein;
  final double carbohydrates;
  final double fat;
}

class _MissingNutrientsDialog extends StatefulWidget {
  const _MissingNutrientsDialog({required this.nutrition});

  final UsdaNutrition nutrition;

  @override
  State<_MissingNutrientsDialog> createState() =>
      _MissingNutrientsDialogState();
}

class _MissingNutrientsDialogState extends State<_MissingNutrientsDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _calories = _controller(widget.nutrition.calories);
  late final _protein = _controller(widget.nutrition.protein);
  late final _carbohydrates = _controller(widget.nutrition.carbohydrates);
  late final _fat = _controller(widget.nutrition.fat);

  TextEditingController _controller(double? value) =>
      TextEditingController(text: value == null ? '' : _format(value));

  @override
  void dispose() {
    _calories.dispose();
    _protein.dispose();
    _carbohydrates.dispose();
    _fat.dispose();
    super.dispose();
  }

  String? _validate(String? value) {
    final number = double.tryParse(value?.trim() ?? '');
    if (number == null || !number.isFinite || number < 0) {
      return 'Enter a value of 0 or more.';
    }
    return null;
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(
      context,
      _MissingNutrients(
        calories: double.parse(_calories.text),
        protein: double.parse(_protein.text),
        carbohydrates: double.parse(_carbohydrates.text),
        fat: double.parse(_fat.text),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Complete missing nutrition'),
    content: SingleChildScrollView(
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Unavailable USDA nutrients are blank, not zero. Enter values '
              'for each missing field. Supplied values will be marked as '
              'user-corrected.',
            ),
            _field(_calories, 'Calories (kcal)'),
            _field(_protein, 'Protein (g)'),
            _field(_carbohydrates, 'Carbohydrates (g)'),
            _field(_fat, 'Fat (g)'),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: _save, child: const Text('Add food')),
    ],
  );

  Widget _field(TextEditingController controller, String label) =>
      TextFormField(
        controller: controller,
        decoration: InputDecoration(labelText: label),
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        validator: _validate,
      );
}

String _format(double value) => value == value.roundToDouble()
    ? value.toInt().toString()
    : value.toStringAsFixed(1);

double? _scaled(double? value, double servings) =>
    value == null ? null : value * servings;
