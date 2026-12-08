import 'package:material_ui/material_ui.dart';

import '../data/food_item.dart';
import '../data/usda_food.dart';
import '../data/usda_food_service.dart';
import '../theme/app_theme.dart';
import '../widgets/pb_widgets.dart';

class UsdaFoodSearchScreen extends StatefulWidget {
  const UsdaFoodSearchScreen({
    super.key,
    required this.foodService,
    this.initialQuery,
  });

  final UsdaFoodService foodService;

  /// Optional label to prefill and search when the screen opens.
  final String? initialQuery;

  @override
  State<UsdaFoodSearchScreen> createState() => _UsdaFoodSearchScreenState();
}

class _UsdaFoodSearchScreenState extends State<UsdaFoodSearchScreen> {
  static const _dataTypePriority = <String>[
    'Foundation',
    'SR Legacy',
    'Survey (FNDDS)',
    'Branded',
  ];

  final _queryController = TextEditingController();
  List<UsdaFoodSearchResult> _results = [];
  UsdaFoodSearchResult? _selectedResult;
  UsdaFoodDetails? _selectedDetails;
  double _selectedServings = 1;
  String? _selectedDataType;
  String? _searchError;
  String? _detailsError;
  bool _hasSearched = false;
  bool _isSearching = false;
  bool _isLoadingDetails = false;
  bool _canClear = false;
  int _detailsRequestId = 0;

  @override
  void initState() {
    super.initState();
    final initialQuery = widget.initialQuery?.trim();
    if (initialQuery != null && initialQuery.isNotEmpty) {
      _queryController.text = initialQuery;
      _canClear = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _search();
      });
    }
    _queryController.addListener(_onQueryChanged);
  }

  @override
  void dispose() {
    _queryController.removeListener(_onQueryChanged);
    _queryController.dispose();
    super.dispose();
  }

  void _onQueryChanged() {
    final canClear = _queryController.text.isNotEmpty;
    if (canClear != _canClear) setState(() => _canClear = canClear);
  }

  List<UsdaFoodSearchResult> get _filteredResults {
    final dataType = _selectedDataType;
    if (dataType == null) return _results;
    return _results
        .where((result) => result.dataType == dataType)
        .toList(growable: false);
  }

  List<String> get _availableDataTypes {
    final present = _results.map((result) => result.dataType).toSet();
    return [
      ..._dataTypePriority.where(present.contains),
      ...present.where((type) => !_dataTypePriority.contains(type)),
    ];
  }

  String get _countLabel {
    if (_selectedDataType != null) {
      return 'Results (${_filteredResults.length} of ${_results.length})';
    }
    return '${_results.length} results · Source: USDA FoodData Central';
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

    _detailsRequestId++;
    setState(() {
      _isSearching = true;
      _hasSearched = true;
      _searchError = null;
      _detailsError = null;
      _selectedResult = null;
      _selectedDetails = null;
      _selectedDataType = null;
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
    final requestId = ++_detailsRequestId;
    setState(() {
      _selectedResult = result;
      _selectedDetails = null;
      _selectedServings = 1;
      _detailsError = null;
      _isLoadingDetails = true;
    });
    try {
      final details = await widget.foodService.getFoodDetails(result.fdcId);
      if (!mounted ||
          requestId != _detailsRequestId ||
          _selectedResult?.fdcId != result.fdcId) {
        return;
      }
      setState(() => _selectedDetails = details);
    } on UsdaFoodServiceException catch (error) {
      if (mounted &&
          requestId == _detailsRequestId &&
          _selectedResult?.fdcId == result.fdcId) {
        setState(() => _detailsError = error.message);
      }
    } on Exception catch (error) {
      if (mounted &&
          requestId == _detailsRequestId &&
          _selectedResult?.fdcId == result.fdcId) {
        setState(() => _detailsError = 'USDA lookup failed: $error');
      }
    } finally {
      if (mounted &&
          requestId == _detailsRequestId &&
          _selectedResult?.fdcId == result.fdcId) {
        setState(() => _isLoadingDetails = false);
      }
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

  Future<void> _addOwnValues() async {
    final item = await showDialog<FoodItem>(
      context: context,
      builder: (_) => const _ManualFoodDialog(),
    );
    if (item != null && mounted) Navigator.pop(context, item);
  }

  void _selectDataType(String? dataType) {
    setState(() {
      _selectedDataType = dataType;
      final selected = _selectedResult;
      if (selected != null &&
          dataType != null &&
          selected.dataType != dataType) {
        _detailsRequestId++;
        _selectedResult = null;
        _selectedDetails = null;
        _detailsError = null;
        _isLoadingDetails = false;
      }
    });
  }

  void _clearSearch() {
    _detailsRequestId++;
    _queryController.clear();
    setState(() {
      _results = [];
      _hasSearched = false;
      _searchError = null;
      _detailsError = null;
      _selectedResult = null;
      _selectedDetails = null;
      _selectedDataType = null;
      _isLoadingDetails = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final filteredResults = _filteredResults;
    final details = _selectedDetails;

    return PbPageScaffold(
      title: 'Find a food',
      subtitle: 'Search USDA FoodData Central',
      bottomBar: details == null
          ? null
          : SafeArea(
              top: false,
              child: Container(
                color: AppColors.background,
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
                child: PbPrimaryButton(
                  key: const Key('usda-add'),
                  label: 'Use this food',
                  icon: Icons.check_rounded,
                  onPressed: _addSelectedFood,
                ),
              ),
            ),
      children: [
        TextField(
          key: const Key('usda-search-field'),
          controller: _queryController,
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => _search(),
          decoration: InputDecoration(
            hintText: 'Search foods',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_canClear)
                  IconButton(
                    tooltip: 'Clear search',
                    onPressed: _clearSearch,
                    icon: const Icon(Icons.clear),
                  ),
                IconButton(
                  key: const Key('usda-search-button'),
                  tooltip: 'Search',
                  onPressed: _isSearching ? null : _search,
                  icon: _isSearching
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.arrow_forward_rounded),
                ),
              ],
            ),
          ),
        ),
        if (_isSearching) ...[
          const SizedBox(height: 10),
          const LinearProgressIndicator(),
        ],
        if (_searchError != null) ...[
          const SizedBox(height: 14),
          _SearchMessage(message: _searchError!, isError: true),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            key: const Key('usda-search-retry'),
            onPressed: _isSearching ? null : _search,
            icon: const Icon(Icons.refresh),
            label: const Text('Retry'),
          ),
        ],
        if (_hasSearched && !_isSearching && _searchError == null) ...[
          const SizedBox(height: 14),
          Text(_countLabel, style: AppText.small),
          if (_results.isEmpty) ...[
            const SizedBox(height: 10),
            const _EmptyResults(
              message:
                  'Check the spelling or try a simpler name, like "rice" or '
                  '"bowl".',
            ),
          ] else ...[
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  PbChoiceChip(
                    chipKey: const Key('usda-filter-all'),
                    label: 'All (${_results.length})',
                    selected: _selectedDataType == null,
                    onSelected: () => _selectDataType(null),
                  ),
                  for (final dataType in _availableDataTypes) ...[
                    const SizedBox(width: 8),
                    PbChoiceChip(
                      chipKey: Key('usda-filter-$dataType'),
                      label:
                          '${_shortDataType(dataType)} '
                          '(${_results.where((result) => result.dataType == dataType).length})',
                      selected: _selectedDataType == dataType,
                      onSelected: () => _selectDataType(dataType),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (filteredResults.isEmpty)
              _EmptyResults(
                message:
                    'No $_selectedDataType foods in these results. '
                    'Choose another category or search again.',
              )
            else
              ..._resultWidgets(filteredResults),
          ],
        ],
        const SizedBox(height: 22),
        _ManualEntryLink(onPressed: _addOwnValues),
      ],
    );
  }

  List<Widget> _resultWidgets(List<UsdaFoodSearchResult> results) {
    final widgets = <Widget>[];
    for (var index = 0; index < results.length; index++) {
      final result = results[index];
      final isSelected = _selectedResult?.fdcId == result.fdcId;
      widgets.add(
        _ResultCard(
          result: result,
          selected: isSelected,
          details: isSelected ? _selectedDetails : null,
          isLoading: isSelected && _isLoadingDetails,
          error: isSelected ? _detailsError : null,
          servings: _selectedServings,
          onTap: () => _selectFood(result),
          onRetry: () => _selectFood(result),
          onServingsChanged: (servings) {
            setState(() => _selectedServings = servings);
          },
        ),
      );
      if (index < results.length - 1) {
        widgets.add(const Divider(height: 1));
      }
    }
    return widgets;
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({
    required this.result,
    required this.selected,
    required this.details,
    required this.isLoading,
    required this.error,
    required this.servings,
    required this.onTap,
    required this.onRetry,
    required this.onServingsChanged,
  });

  final UsdaFoodSearchResult result;
  final bool selected;
  final UsdaFoodDetails? details;
  final bool isLoading;
  final String? error;
  final double servings;
  final VoidCallback onTap;
  final VoidCallback onRetry;
  final ValueChanged<double> onServingsChanged;

  @override
  Widget build(BuildContext context) {
    return KeyedSubtree(
      key: Key('usda-result-${result.fdcId}'),
      child: selected ? _buildSelected(context) : _buildCollapsed(),
    );
  }

  Widget _buildCollapsed() {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 13),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(result.description, style: AppText.cardTitle),
                  const SizedBox(height: 3),
                  Text(_resultSubtitle(result), style: AppText.small),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: AppColors.faint,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSelected(BuildContext context) {
    final details = this.details;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: PbSurface(
        borderColor: AppColors.primary,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(result.description, style: AppText.cardTitle),
                      const SizedBox(height: 3),
                      Text(
                        details == null
                            ? _resultSubtitle(result)
                            : _servingBasis(details),
                        style: AppText.small,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(
                  Icons.check_circle_rounded,
                  size: 22,
                  color: AppColors.primary,
                ),
              ],
            ),
            if (isLoading) ...[
              const SizedBox(height: 12),
              const LinearProgressIndicator(),
              const SizedBox(height: 6),
              const Text('Loading nutrition…', style: AppText.small),
            ] else if (error != null) ...[
              const SizedBox(height: 12),
              _SearchMessage(message: error!, isError: true),
              const SizedBox(height: 6),
              TextButton.icon(
                key: const Key('usda-details-retry'),
                onPressed: onRetry,
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('Retry'),
              ),
            ] else if (details != null) ...[
              const SizedBox(height: 14),
              if (details.hasCompleteNutrition)
                PbMetricRow(
                  calories: _scaled(details.nutrition.calories!, servings)!,
                  protein: _scaled(details.nutrition.protein!, servings)!,
                  carbohydrates: _scaled(
                    details.nutrition.carbohydrates!,
                    servings,
                  )!,
                  fat: _scaled(details.nutrition.fat!, servings)!,
                )
              else
                Text(
                  'Some nutrition values are unavailable. You can enter them '
                  'before adding.',
                  style: AppText.small,
                ),
              const SizedBox(height: 12),
              const PbDivider(),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Serving', style: AppText.cardTitle),
                        const SizedBox(height: 2),
                        Text(
                          '${_format(details.servingAmount)} '
                          '${details.servingUnit}',
                          style: AppText.small,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Remove half a serving',
                    onPressed: servings <= 0.5
                        ? null
                        : () => onServingsChanged(servings - 0.5),
                    icon: const Icon(Icons.remove_circle_outline, size: 24),
                  ),
                  SizedBox(
                    width: 34,
                    child: Text(
                      _format(servings),
                      textAlign: TextAlign.center,
                      style: AppText.metricSmall,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Add half a serving',
                    onPressed: servings >= 50
                        ? null
                        : () => onServingsChanged(servings + 0.5),
                    icon: const Icon(Icons.add_circle_outline, size: 24),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ManualEntryLink extends StatelessWidget {
  const _ManualEntryLink({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text("Can't find it?", style: AppText.small),
        const SizedBox(height: 2),
        PbTextLink(
          key: const Key('usda-add-own-values'),
          label: 'Add your own values',
          onPressed: onPressed,
        ),
      ],
    );
  }
}

class _EmptyResults extends StatelessWidget {
  const _EmptyResults({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return PbEmptyState(
      compact: true,
      icon: Icons.search_off,
      title: 'No foods found',
      message: message,
    );
  }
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

class _ManualFoodDialog extends StatefulWidget {
  const _ManualFoodDialog();

  @override
  State<_ManualFoodDialog> createState() => _ManualFoodDialogState();
}

class _ManualFoodDialogState extends State<_ManualFoodDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _caloriesController = TextEditingController();
  final _proteinController = TextEditingController();
  final _carbohydratesController = TextEditingController();
  final _fatController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _caloriesController.dispose();
    _proteinController.dispose();
    _carbohydratesController.dispose();
    _fatController.dispose();
    super.dispose();
  }

  double _value(TextEditingController controller) =>
      double.parse(controller.text.trim());

  String? _validateNumber(String? value) {
    final number = double.tryParse(value?.trim() ?? '');
    if (number == null || !number.isFinite || number < 0) {
      return 'Enter a number of 0 or more.';
    }
    return null;
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final name = _nameController.text.trim();
    if (name.isEmpty) return;
    Navigator.pop(
      context,
      FoodItem(
        name: name,
        servingAmount: 1,
        servingUnit: 'serving',
        servings: 1,
        caloriesPerServing: _value(_caloriesController),
        proteinPerServing: _value(_proteinController),
        carbohydratesPerServing: _value(_carbohydratesController),
        fatPerServing: _value(_fatController),
        nutritionSource: NutritionSource.userEntered,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: const Text('Add your own values'),
    content: Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextFormField(
            key: const Key('manual-food-name'),
            controller: _nameController,
            decoration: const InputDecoration(labelText: 'Food name'),
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Enter a food name.'
                : null,
          ),
          const SizedBox(height: 12),
          const Text('Enter nutrition per serving.'),
          const SizedBox(height: 12),
          _numericField(
            _caloriesController,
            'Calories (kcal)',
            const Key('manual-food-calories'),
          ),
          const SizedBox(height: 12),
          _numericField(
            _proteinController,
            'Protein (g)',
            const Key('manual-food-protein'),
          ),
          const SizedBox(height: 12),
          _numericField(
            _carbohydratesController,
            'Carbohydrates (g)',
            const Key('manual-food-carbohydrates'),
          ),
          const SizedBox(height: 12),
          _numericField(
            _fatController,
            'Fat (g)',
            const Key('manual-food-fat'),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: _submit, child: const Text('Add food')),
    ],
  );

  Widget _numericField(
    TextEditingController controller,
    String label,
    Key key,
  ) => TextFormField(
    key: key,
    controller: controller,
    decoration: InputDecoration(labelText: label),
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    validator: _validateNumber,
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
    scrollable: true,
    title: const Text('Complete missing nutrition'),
    content: Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Enter the missing USDA values. They will be marked as '
            'user-corrected.',
          ),
          const SizedBox(height: 12),
          _field(_calories, 'Calories (kcal)'),
          const SizedBox(height: 12),
          _field(_protein, 'Protein (g)'),
          const SizedBox(height: 12),
          _field(_carbohydrates, 'Carbohydrates (g)'),
          const SizedBox(height: 12),
          _field(_fat, 'Fat (g)'),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: _save, child: const Text('Use food')),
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

String _resultSubtitle(UsdaFoodSearchResult result) {
  final brand = result.brandName ?? result.brandOwner;
  final unit = result.servingSizeUnit ?? '';
  final serving = result.servingSize == null
      ? null
      : 'per ${_format(result.servingSize!)} $unit'.trim();
  return [brand, serving, result.dataType].whereType<String>().join(' · ');
}

String _servingBasis(UsdaFoodDetails details) {
  final basis = switch (details.nutritionBasis) {
    UsdaNutritionBasis.brandedLabelServing => 'manufacturer label serving',
    UsdaNutritionBasis.per100Grams => 'per 100 g',
    UsdaNutritionBasis.foodPortion => 'USDA food portion',
  };
  return 'Serving basis: ${_format(details.servingAmount)} '
      '${details.servingUnit} · $basis';
}

String _shortDataType(String dataType) => switch (dataType) {
  'Survey (FNDDS)' => 'FNDDS',
  _ => dataType,
};

String _format(double value) => value == value.roundToDouble()
    ? value.toInt().toString()
    : value.toStringAsFixed(1);

double? _scaled(double? value, double servings) =>
    value == null ? null : value * servings;
