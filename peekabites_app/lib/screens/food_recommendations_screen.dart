import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/food_catalogue.dart';
import '../data/food_catalogue_service.dart';
import '../data/meal_repository.dart';
import '../data/user_profile.dart';
import '../data/user_repository.dart';
import '../theme/app_theme.dart';
import '../widgets/pb_widgets.dart';

const _mealCategories = <String>['breakfast', 'lunch', 'dinner', 'snack'];
const _categoryOrder = <String>[
  'protein',
  'grain',
  'vegetable',
  'fruit',
  'dairy',
  'fat',
  'snack',
];

class FoodRecommendationsScreen extends StatefulWidget {
  const FoodRecommendationsScreen({
    super.key,
    required this.userId,
    required this.mealRepository,
    required this.userRepository,
    this.catalogueService,
    this.embedded = false,
  });

  final String userId;
  final MealRepository mealRepository;
  final UserRepository userRepository;
  final FoodCatalogueService? catalogueService;
  final bool embedded;

  @override
  State<FoodRecommendationsScreen> createState() =>
      _FoodRecommendationsScreenState();
}

class _FoodRecommendationsScreenState extends State<FoodRecommendationsScreen> {
  late final FoodCatalogueService _catalogueService =
      widget.catalogueService ?? FoodCatalogueService();
  FoodCatalogue? _catalogue;
  UserProfile? _profile;
  StreamSubscription<UserProfile?>? _profileSubscription;
  bool _hasProfileSnapshot = false;
  bool _isLoading = true;
  int? _savingFdcId;
  String? _error;
  String? _selectedCategory;

  @override
  void initState() {
    super.initState();
    _profileSubscription = widget.userRepository
        .watchProfile(widget.userId)
        .listen(
          (profile) {
            if (!mounted) return;
            setState(() {
              _hasProfileSnapshot = true;
              _profile = profile;
              if (_selectedCategory != null &&
                  !_categories.contains(_selectedCategory)) {
                _selectedCategory = null;
              }
            });
          },
          onError: (Object _) {
            // The catalogue error surface already covers load failures.
          },
        );
    _load();
  }

  @override
  void dispose() {
    _profileSubscription?.cancel();
    super.dispose();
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
        if (!_hasProfileSnapshot) {
          _profile = results[1] as UserProfile?;
        }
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
      limit: 100,
    );
  }

  List<CatalogueFood> get _visibleRecommendations {
    final category = _selectedCategory;
    if (category == null) return _recommendations;
    return _recommendations
        .where((food) => food.category == category)
        .toList(growable: false);
  }

  List<String> get _categories {
    final present = _recommendations.map((food) => food.category).toSet();
    final ordered = <String>[
      ..._categoryOrder.where(present.contains),
      ...present.where((category) => !_categoryOrder.contains(category)),
    ];
    return ordered;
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
    final body = _body(context);
    if (widget.embedded) {
      return SafeArea(
        bottom: false,
        child: Column(
          children: [
            PbTopBar(
              title: 'Food ideas',
              subtitle: _preferenceSummary,
              showBack: false,
            ),
            Expanded(child: body),
          ],
        ),
      );
    }
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            PbTopBar(
              title: 'Food ideas',
              subtitle: _preferenceSummary,
              showBack: true,
            ),
            Expanded(child: body),
          ],
        ),
      ),
    );
  }

  Widget _body(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null && _catalogue == null) {
      return PbScrollBody(
        children: [
          PbMessageCard(message: _error!, isError: true),
          const SizedBox(height: 12),
          PbSecondaryButton(
            label: 'Retry',
            icon: Icons.refresh,
            onPressed: _load,
          ),
        ],
      );
    }

    final recommendations = _recommendations;
    final visible = _visibleRecommendations;
    final categories = _categories;

    return PbScrollBody(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
      onRefresh: _load,
      children: [
        if (_error != null) ...[
          PbMessageCard(message: _error!, isError: true),
          const SizedBox(height: 12),
        ],
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              PbChoiceChip(
                label: 'For you',
                selected: _selectedCategory == null,
                onSelected: () => setState(() => _selectedCategory = null),
              ),
              for (final category in categories) ...[
                const SizedBox(width: 8),
                PbChoiceChip(
                  label: _categoryLabel(category),
                  selected: _selectedCategory == category,
                  onSelected: () =>
                      setState(() => _selectedCategory = category),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 18),
        if (recommendations.isEmpty)
          PbEmptyState(
            icon: Icons.eco_outlined,
            title: 'No foods match your preferences',
            message:
                'Try removing an allergen or changing your diet on the '
                'Profile tab.',
            action: SizedBox(
              width: 180,
              child: PbSecondaryButton(
                label: 'Refresh ideas',
                icon: Icons.refresh,
                onPressed: _load,
              ),
            ),
          )
        else if (visible.isEmpty)
          PbEmptyState(
            compact: true,
            icon: Icons.tune,
            title: 'No ideas for this filter',
            message: 'Try another meal category to see more food ideas.',
            action: SizedBox(
              width: 180,
              child: PbPrimaryButton(
                label: 'Show For you',
                onPressed: () => setState(() => _selectedCategory = null),
              ),
            ),
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final cardWidth = (constraints.maxWidth - 12) / 2;
              return Wrap(
                spacing: 12,
                runSpacing: 14,
                children: [
                  for (final food in visible)
                    SizedBox(
                      width: cardWidth,
                      child: _FoodCard(
                        food: food,
                        isSaving: _savingFdcId == food.fdcId,
                        onAdd: _savingFdcId == null
                            ? () => _addFood(food)
                            : null,
                      ),
                    ),
                ],
              );
            },
          ),
        const SizedBox(height: 22),
        const _Footnote(
          icon: Icons.info_outline,
          message:
              'Listed allergens may be incomplete. Check ingredients and '
              'labels.',
        ),
        const SizedBox(height: 8),
        const _Footnote(
          icon: Icons.verified_outlined,
          message:
              'Nutrition values are per serving from USDA FoodData Central. '
              'Allergen tags are a guide, not a guarantee.',
        ),
      ],
    );
  }
}

class _FoodCard extends StatelessWidget {
  const _FoodCard({
    required this.food,
    required this.isSaving,
    required this.onAdd,
  });

  final CatalogueFood food;
  final bool isSaving;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    final allergens = (food.allergens.toList()..sort()).map(allergenLabel);
    final hasAllergens = food.allergens.isNotEmpty;
    final allergenList = allergens.toList(growable: false);
    final shownAllergens = allergenList.take(2).join(', ');
    final remainingAllergens = allergenList.skip(2).toList(growable: false);
    return PbSurface(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 104,
            decoration: const BoxDecoration(
              color: AppColors.primarySoft,
              borderRadius: BorderRadius.vertical(top: Radius.circular(19)),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (food.imageAsset case final imageAsset?)
                  Image.asset(
                    imageAsset,
                    fit: BoxFit.cover,
                    cacheWidth: 800,
                    semanticLabel: food.name,
                    errorBuilder: (_, _, _) => _categoryImage(),
                  )
                else
                  _categoryImage(),
                Positioned(
                  top: 8,
                  right: 8,
                  child: Material(
                    color: AppColors.surface,
                    shape: const CircleBorder(
                      side: BorderSide(color: AppColors.border),
                    ),
                    child: InkWell(
                      key: Key('recommendation-add-${food.fdcId}'),
                      customBorder: const CircleBorder(),
                      onTap: onAdd,
                      child: SizedBox(
                        width: 34,
                        height: 34,
                        child: isSaving
                            ? const Padding(
                                padding: EdgeInsets.all(9),
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(
                                Icons.add_rounded,
                                size: 20,
                                color: AppColors.primary,
                              ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  food.name,
                  style: AppText.cardTitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 3),
                Text(
                  '${formatNumber(food.caloriesPerServing)} kcal · '
                  '${formatNumber(food.proteinPerServing)}g protein',
                  style: AppText.small,
                ),
                const SizedBox(height: 8),
                if (hasAllergens) ...[
                  PbBadge(
                    label: 'Contains: $shownAllergens',
                    tone: PbBadgeTone.warning,
                    maxLines: 2,
                  ),
                  if (remainingAllergens.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Also: ${remainingAllergens.join(', ')}',
                      style: AppText.small,
                    ),
                  ],
                ] else
                  const PbBadge(label: 'No allergens listed'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _categoryImage() => Image.asset(
    _categoryImageAsset(food.category),
    fit: BoxFit.cover,
    cacheWidth: 800,
    semanticLabel: _categoryLabel(food.category),
    errorBuilder: (_, _, _) => _categoryIconImage(),
  );

  Widget _categoryIconImage() => Center(
    child: Icon(
      _categoryIcon(food.category),
      size: 40,
      color: AppColors.primary.withValues(alpha: 0.82),
    ),
  );
}

String _categoryImageAsset(String category) => switch (category) {
  'grain' => 'assets/images/category_grain.webp',
  'vegetable' => 'assets/images/category_vegetable.webp',
  'fruit' => 'assets/images/category_fruit.webp',
  'dairy' => 'assets/images/category_dairy.webp',
  'fat' => 'assets/images/category_fat.webp',
  'snack' => 'assets/images/category_snack.webp',
  _ => 'assets/images/category_protein.webp',
};

class _Footnote extends StatelessWidget {
  const _Footnote({required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: AppColors.muted),
        const SizedBox(width: 8),
        Expanded(child: Text(message, style: AppText.small)),
      ],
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
                  'Servings of ${formatNumber(widget.food.servingAmount)} '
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

String _categoryLabel(String value) => switch (value) {
  'grain' => 'Grains',
  'vegetable' => 'Vegetables',
  'fat' => 'Fats',
  'snack' => 'Snacks',
  'dairy' => 'Dairy',
  'fruit' => 'Fruit',
  'protein' => 'Protein',
  _ => capitalizeFirst(value.replaceAll('_', ' ')),
};

IconData _categoryIcon(String category) => switch (category) {
  'grain' => Icons.rice_bowl_outlined,
  'vegetable' => Icons.eco_outlined,
  'fruit' => Icons.local_florist_outlined,
  'dairy' => Icons.local_drink_outlined,
  'fat' => Icons.opacity_outlined,
  'snack' => Icons.bakery_dining_outlined,
  _ => Icons.restaurant_outlined,
};
