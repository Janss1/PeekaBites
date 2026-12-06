import 'package:material_ui/material_ui.dart';

import '../data/food_catalogue.dart';
import '../data/food_catalogue_service.dart';
import '../data/meal_repository.dart';
import '../data/user_profile.dart';
import '../data/user_repository.dart';

const _mealCategories = <String>['breakfast', 'lunch', 'dinner', 'snack'];

class FoodRecommendationsScreen extends StatefulWidget {
  const FoodRecommendationsScreen({
    super.key,
    required this.userId,
    required this.mealRepository,
    required this.userRepository,
    this.catalogueService,
  });

  final String userId;
  final MealRepository mealRepository;
  final UserRepository userRepository;
  final FoodCatalogueService? catalogueService;

  @override
  State<FoodRecommendationsScreen> createState() =>
      _FoodRecommendationsScreenState();
}

class _FoodRecommendationsScreenState extends State<FoodRecommendationsScreen> {
  late final FoodCatalogueService _catalogueService =
      widget.catalogueService ?? FoodCatalogueService();
  FoodCatalogue? _catalogue;
  UserProfile? _profile;
  bool _isLoading = true;
  int? _savingFdcId;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final results = await Future.wait<Object?>([
        _catalogueService.load(),
        widget.userRepository.fetchProfile(widget.userId),
      ]);
      if (!mounted) return;
      setState(() {
        _catalogue = results[0]! as FoodCatalogue;
        _profile = results[1] as UserProfile?;
      });
    } on Exception catch (error) {
      if (mounted) {
        setState(() => _error = 'Unable to load food ideas: $error');
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  List<CatalogueFood> get _recommendations {
    final catalogue = _catalogue;
    if (catalogue == null) return const <CatalogueFood>[];
    return catalogue.recommendations(
      dietaryPreference: _profile?.dietaryPreference ?? DietaryPreference.none,
      allergens: _profile?.allergens ?? const <String>{},
    );
  }

  String get _preferenceSummary {
    final profile = _profile;
    final diet = dietaryPreferenceLabel(
      profile?.dietaryPreference ?? DietaryPreference.none,
    );
    final allergens = profile?.allergens ?? const <String>{};
    final allergenText = allergens.isEmpty
        ? 'no allergens selected'
        : 'avoiding ${(allergens.toList()..sort()).map(allergenLabel).join(', ')}';
    return 'Diet: $diet · $allergenText';
  }

  Future<void> _addFood(CatalogueFood food) async {
    final request = await showDialog<_LogFoodRequest>(
      context: context,
      builder: (_) => _LogFoodDialog(food: food),
    );
    if (request == null || !mounted) return;

    setState(() {
      _savingFdcId = food.fdcId;
      _error = null;
    });
    try {
      await widget.mealRepository.saveMeal(
        uid: widget.userId,
        category: request.category,
        items: [food.toFoodItem(servings: request.servings)],
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Added ${food.name} to ${request.category}.')),
      );
    } on Exception catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Unable to add this food: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _savingFdcId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Recommended foods')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Text(
                  'Food ideas for you',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 4),
                Text(
                  _preferenceSummary,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  'Update your diet and allergens on the Profile tab. '
                  'Recommendations are ranked by protein per calorie from a '
                  'curated USDA catalogue.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  _RecommendationMessage(message: _error!, isError: true),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    key: const Key('recommendations-retry'),
                    onPressed: _load,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Retry'),
                  ),
                ],
                const SizedBox(height: 16),
                if (!_isLoading && _error == null && _recommendations.isEmpty)
                  const _RecommendationMessage(
                    message:
                        'No foods match your preferences. Try removing an '
                        'allergen or changing your diet on the Profile tab.',
                  )
                else
                  ..._recommendations.map(
                    (food) => _RecommendationCard(
                      food: food,
                      isSaving: _savingFdcId == food.fdcId,
                      onAdd: _savingFdcId == null ? () => _addFood(food) : null,
                    ),
                  ),
                const SizedBox(height: 12),
                Text(
                  'Nutrition values are per 100 g from USDA FoodData Central. '
                  'Allergen tags are a guide, not a guarantee. Check '
                  'ingredients and labels before eating.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
    );
  }
}

class _RecommendationCard extends StatelessWidget {
  const _RecommendationCard({
    required this.food,
    required this.isSaving,
    required this.onAdd,
  });

  final CatalogueFood food;
  final bool isSaving;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    final tags = (food.dietaryTags.toList()..sort())
        .map(_dietaryTagLabel)
        .join(' · ');
    return Card(
      key: Key('food-recommendation-${food.fdcId}'),
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    food.name,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                Text(
                  '${_formatNumber(food.caloriesPerServing)} kcal',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              '${_categoryLabel(food.category)} · USDA ${food.dataType} · '
              'per ${_formatNumber(food.servingAmount)} ${food.servingUnit}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 14,
              runSpacing: 6,
              children: [
                Text('Protein ${_formatNumber(food.proteinPerServing)} g'),
                Text('Carbs ${_formatNumber(food.carbohydratesPerServing)} g'),
                Text('Fat ${_formatNumber(food.fatPerServing)} g'),
              ],
            ),
            if (tags.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(tags, style: Theme.of(context).textTheme.bodySmall),
            ],
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.icon(
                key: Key('recommendation-add-${food.fdcId}'),
                onPressed: onAdd,
                icon: isSaving
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.add),
                label: Text(isSaving ? 'Adding…' : 'Add to meal'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LogFoodRequest {
  const _LogFoodRequest({required this.category, required this.servings});

  final String category;
  final double servings;
}

class _LogFoodDialog extends StatefulWidget {
  const _LogFoodDialog({required this.food});

  final CatalogueFood food;

  @override
  State<_LogFoodDialog> createState() => _LogFoodDialogState();
}

class _LogFoodDialogState extends State<_LogFoodDialog> {
  final _formKey = GlobalKey<FormState>();
  final _servingsController = TextEditingController(text: '1');
  String _category = 'lunch';

  @override
  void dispose() {
    _servingsController.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(
      context,
      _LogFoodRequest(
        category: _category,
        servings: double.parse(_servingsController.text.trim()),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('Add ${widget.food.name}'),
    content: Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DropdownButtonFormField<String>(
            key: const Key('recommendation-category'),
            initialValue: _category,
            decoration: const InputDecoration(
              labelText: 'Meal',
              border: OutlineInputBorder(),
            ),
            items: _mealCategories
                .map(
                  (category) => DropdownMenuItem(
                    value: category,
                    child: Text(_categoryLabel(category)),
                  ),
                )
                .toList(growable: false),
            onChanged: (value) {
              if (value != null) setState(() => _category = value);
            },
          ),
          const SizedBox(height: 10),
          TextFormField(
            key: const Key('recommendation-servings'),
            controller: _servingsController,
            decoration: InputDecoration(
              labelText:
                  'Servings of ${_formatNumber(widget.food.servingAmount)} '
                  '${widget.food.servingUnit}',
              border: const OutlineInputBorder(),
            ),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            validator: (value) {
              final servings = double.tryParse(value?.trim() ?? '');
              if (servings == null || !servings.isFinite || servings <= 0) {
                return 'Enter a number greater than 0.';
              }
              if (servings > 50) return 'Enter up to 50 servings.';
              return null;
            },
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        key: const Key('recommendation-save'),
        onPressed: _save,
        child: const Text('Add meal'),
      ),
    ],
  );
}

class _RecommendationMessage extends StatelessWidget {
  const _RecommendationMessage({required this.message, this.isError = false});

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: isError
          ? Theme.of(context).colorScheme.errorContainer
          : Theme.of(context).colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Text(message),
  );
}

String _categoryLabel(String value) =>
    value.isEmpty ? value : '${value[0].toUpperCase()}${value.substring(1)}';

String _dietaryTagLabel(String tag) => switch (tag) {
  'gluten_free' => 'Gluten free',
  'dairy_free' => 'Dairy free',
  _ => _categoryLabel(tag.replaceAll('_', ' ')),
};

String _formatNumber(double value) => value == value.roundToDouble()
    ? value.toInt().toString()
    : value.toStringAsFixed(1);
