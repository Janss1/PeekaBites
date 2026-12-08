import 'dart:io';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../data/food_item.dart';
import '../data/meal_photo_store.dart';
import '../data/meal_record.dart';
import '../data/meal_repository.dart';
import '../theme/app_theme.dart';
import '../widgets/pb_widgets.dart';

const _mealCategories = <String>['breakfast', 'lunch', 'dinner', 'snack'];

class MealDetailScreen extends StatefulWidget {
  const MealDetailScreen({
    super.key,
    required this.userId,
    required this.meal,
    required this.mealRepository,
  });

  final String userId;
  final MealRecord meal;
  final MealRepository mealRepository;

  @override
  State<MealDetailScreen> createState() => _MealDetailScreenState();
}

class _MealDetailScreenState extends State<MealDetailScreen> {
  late MealRecord _meal = widget.meal;
  late String _savedCategory = widget.meal.category;
  late String _selectedCategory = widget.meal.category;
  bool _isSavingCategory = false;
  bool _isSavingItem = false;
  bool _isDeleting = false;
  String? _error;

  bool get _canEdit => _meal.mealId != null && _meal.items.length == 1;

  String get _editRestriction {
    if (_meal.items.length > 1) {
      return 'This older meal contains multiple food items. You can view and '
          'delete it, but its food details and category cannot be edited.';
    }
    if (_meal.mealId == null) {
      return 'This meal cannot be edited because it has no saved document ID.';
    }
    return 'This meal cannot be edited.';
  }

  Future<void> _saveCategory() async {
    final mealId = _meal.mealId;
    if (mealId == null ||
        _selectedCategory == _savedCategory ||
        _isSavingCategory) {
      return;
    }

    setState(() {
      _isSavingCategory = true;
      _error = null;
    });
    try {
      await widget.mealRepository.updateMealCategory(
        uid: widget.userId,
        mealId: mealId,
        category: _selectedCategory,
      );
      if (!mounted) return;
      setState(() {
        _savedCategory = _selectedCategory;
        _meal = _withCategory(_meal, _savedCategory);
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Meal category updated.')));
    } on Exception catch (error) {
      if (mounted) {
        setState(() => _error = 'Unable to update this meal: $error');
      }
    } finally {
      if (mounted) setState(() => _isSavingCategory = false);
    }
  }

  Future<void> _editItem() async {
    final mealId = _meal.mealId;
    if (mealId == null || _meal.items.length != 1 || _isSavingItem) return;

    final updatedItem = await showDialog<FoodItem>(
      context: context,
      builder: (_) => _EditMealItemDialog(item: _meal.items.single),
    );
    if (updatedItem == null || !mounted) return;

    setState(() {
      _isSavingItem = true;
      _error = null;
    });
    try {
      await widget.mealRepository.updateMeal(
        uid: widget.userId,
        mealId: mealId,
        category: _savedCategory,
        items: [updatedItem],
      );
      if (!mounted) return;
      setState(() {
        _meal = MealRecord(
          mealId: _meal.mealId,
          category: _savedCategory,
          foodNames: [updatedItem.name],
          items: [updatedItem],
          calories: updatedItem.calories,
          protein: updatedItem.protein,
          carbohydrates: updatedItem.carbohydrates,
          fat: updatedItem.fat,
          createdAt: _meal.createdAt,
        );
      });
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Meal updated.')));
    } on Exception catch (error) {
      if (mounted) {
        setState(() => _error = 'Unable to update this meal: $error');
      }
    } finally {
      if (mounted) setState(() => _isSavingItem = false);
    }
  }

  Future<void> _deleteMeal() async {
    final mealId = _meal.mealId;
    if (mealId == null || _isDeleting) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this meal?'),
        content: const Text(
          'This removes the meal from your history and cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      _isDeleting = true;
      _error = null;
    });
    try {
      await widget.mealRepository.deleteMeal(
        uid: widget.userId,
        mealId: mealId,
      );
      await MealPhotoStore.instance.delete(uid: widget.userId, mealId: mealId);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on Exception catch (error) {
      if (mounted) {
        setState(() {
          _isDeleting = false;
          _error = 'Unable to delete this meal: $error';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PbPageScaffold(
      title: 'Meal details',
      subtitle: _meal.createdAt == null
          ? 'Saving…'
          : DateFormat('EEEE, d MMM yyyy · h:mm a')
                .format(_meal.createdAt!.toLocal()),
      children: [
        _MealSummary(
          userId: widget.userId,
          meal: _meal,
          category: _savedCategory,
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          PbMessageCard(message: _error!, isError: true),
        ],
        const SizedBox(height: 24),
        if (_canEdit) ...[
          PbPrimaryButton(
            key: const Key('edit-meal-item'),
            label: _isSavingItem ? 'Saving…' : 'Edit meal',
            icon: Icons.edit_outlined,
            onPressed: _isSavingItem ? null : _editItem,
          ),
          const SizedBox(height: 24),
          const PbSectionHeader(label: 'Meal'),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            key: const Key('meal-category-dropdown'),
            initialValue: _selectedCategory,
            decoration: const InputDecoration(
              labelText: 'Category',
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
            onChanged: _isSavingCategory
                ? null
                : (value) {
                    if (value != null) {
                      setState(() => _selectedCategory = value);
                    }
                  },
          ),
          const SizedBox(height: 10),
          PbSecondaryButton(
            key: const Key('save-meal-category'),
            label: _isSavingCategory ? 'Saving…' : 'Save',
            icon: Icons.save_outlined,
            onPressed: _isSavingCategory || _selectedCategory == _savedCategory
                ? null
                : _saveCategory,
          ),
        ] else
          PbMessageCard(message: _editRestriction),
        const SizedBox(height: 28),
        TextButton.icon(
          key: const Key('delete-meal'),
          onPressed: _isDeleting ? null : _deleteMeal,
          style: TextButton.styleFrom(foregroundColor: AppColors.danger),
          icon: _isDeleting
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.delete_outline),
          label: Text(_isDeleting ? 'Deleting…' : 'Delete meal'),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

MealRecord _withCategory(MealRecord meal, String category) => MealRecord(
  mealId: meal.mealId,
  category: category,
  foodNames: meal.foodNames,
  items: meal.items,
  calories: meal.calories,
  protein: meal.protein,
  carbohydrates: meal.carbohydrates,
  fat: meal.fat,
  createdAt: meal.createdAt,
);

class _EditMealItemDialog extends StatefulWidget {
  const _EditMealItemDialog({required this.item});

  final FoodItem item;

  @override
  State<_EditMealItemDialog> createState() => _EditMealItemDialogState();
}

class _EditMealItemDialogState extends State<_EditMealItemDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _nameController = TextEditingController(text: widget.item.name);
  late final _servingsController = TextEditingController(
    text: _formatNumber(widget.item.servings),
  );
  late final _caloriesController = TextEditingController(
    text: _formatNumber(widget.item.caloriesPerServing),
  );
  late final _proteinController = TextEditingController(
    text: _formatNumber(widget.item.proteinPerServing),
  );
  late final _carbohydratesController = TextEditingController(
    text: _formatNumber(widget.item.carbohydratesPerServing),
  );
  late final _fatController = TextEditingController(
    text: _formatNumber(widget.item.fatPerServing),
  );

  @override
  void dispose() {
    _nameController.dispose();
    _servingsController.dispose();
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

  String? _validateServings(String? value) {
    final number = double.tryParse(value?.trim() ?? '');
    if (number == null || !number.isFinite || number <= 0) {
      return 'Enter a number greater than 0.';
    }
    if (number > 50 && number != widget.item.servings) {
      return 'Enter up to 50 servings.';
    }
    return null;
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final name = _nameController.text.trim();
    if (name.isEmpty) return;

    final calories = _value(_caloriesController);
    final protein = _value(_proteinController);
    final carbohydrates = _value(_carbohydratesController);
    final fat = _value(_fatController);
    final nutritionChanged =
        calories != widget.item.caloriesPerServing ||
        protein != widget.item.proteinPerServing ||
        carbohydrates != widget.item.carbohydratesPerServing ||
        fat != widget.item.fatPerServing;

    Navigator.pop(
      context,
      widget.item.copyWith(
        name: name,
        servings: _value(_servingsController),
        caloriesPerServing: calories,
        proteinPerServing: protein,
        carbohydratesPerServing: carbohydrates,
        fatPerServing: fat,
        nutritionSource: nutritionChanged
            ? NutritionSource.userCorrected
            : widget.item.nutritionSource,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: const Text('Edit meal'),
    content: Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextFormField(
            key: const Key('edit-meal-name'),
            controller: _nameController,
            decoration: const InputDecoration(labelText: 'Food name'),
            textCapitalization: TextCapitalization.sentences,
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Enter a food name.'
                : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            key: const Key('edit-meal-servings'),
            controller: _servingsController,
            decoration: InputDecoration(
              labelText:
                  'Servings (${_formatNumber(widget.item.servingAmount)} '
                  '${widget.item.servingUnit} each)',
            ),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            validator: _validateServings,
          ),
          const SizedBox(height: 12),
          const Text('Nutrition values are per serving.'),
          const SizedBox(height: 12),
          _numericField(
            _caloriesController,
            'Calories (kcal)',
            const Key('edit-meal-calories'),
          ),
          const SizedBox(height: 12),
          _numericField(
            _proteinController,
            'Protein (g)',
            const Key('edit-meal-protein'),
          ),
          const SizedBox(height: 12),
          _numericField(
            _carbohydratesController,
            'Carbohydrates (g)',
            const Key('edit-meal-carbohydrates'),
          ),
          const SizedBox(height: 12),
          _numericField(_fatController, 'Fat (g)', const Key('edit-meal-fat')),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        key: const Key('save-meal-item'),
        onPressed: _save,
        child: const Text('Save'),
      ),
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

class _MealSummary extends StatelessWidget {
  const _MealSummary({
    required this.userId,
    required this.meal,
    required this.category,
  });

  final String userId;
  final MealRecord meal;
  final String category;

  Future<File?>? get _photo {
    final mealId = meal.mealId;
    if (mealId == null) return null;
    return MealPhotoStore.instance.photo(uid: userId, mealId: mealId);
  }

  @override
  Widget build(BuildContext context) {
    return PbSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FutureBuilder<File?>(
            future: _photo,
            builder: (context, snapshot) {
              final file = snapshot.data;
              if (file == null) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: AspectRatio(
                    aspectRatio: 4 / 3,
                    child: Image.file(
                      file,
                      key: const Key('meal-photo-hero'),
                      fit: BoxFit.cover,
                      cacheWidth: 900,
                      semanticLabel: 'Meal photo',
                    ),
                  ),
                ),
              );
            },
          ),
          Row(
            children: [
              PbMealThumb(icon: _categoryIcon(category), size: 48),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_categoryLabel(category), style: AppText.sectionTitle),
                    const SizedBox(height: 2),
                    Text(
                      '${meal.items.length} food item'
                      '${meal.items.length == 1 ? '' : 's'}',
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (meal.items.isEmpty)
            const Text('This meal has no saved food items.')
          else
            for (final entry in meal.items.asMap().entries) ...[
              Text(entry.value.name, style: AppText.cardTitle, softWrap: true),
              const SizedBox(height: 3),
              Text(
                '${_sourceLabel(entry.value.nutritionSource)} · '
                '${_formatNumber(entry.value.servingAmount)} '
                '${entry.value.servingUnit} per serving',
                style: AppText.small,
                softWrap: true,
              ),
              const SizedBox(height: 3),
              Text(
                '${_formatNumber(entry.value.servings)} servings',
                style: AppText.body,
              ),
              if (entry.key < meal.items.length - 1) ...[
                const SizedBox(height: 12),
                const PbDivider(),
                const SizedBox(height: 12),
              ],
            ],
          const SizedBox(height: 16),
          const PbDivider(),
          const SizedBox(height: 16),
          PbMetricRow(
            calories: meal.calories,
            protein: meal.protein,
            carbohydrates: meal.carbohydrates,
            fat: meal.fat,
          ),
        ],
      ),
    );
  }
}

IconData _categoryIcon(String category) => switch (category) {
  'breakfast' => Icons.free_breakfast_outlined,
  'lunch' => Icons.lunch_dining_outlined,
  'dinner' => Icons.dinner_dining_outlined,
  'snack' => Icons.bakery_dining_outlined,
  _ => Icons.restaurant_outlined,
};

String _sourceLabel(NutritionSource source) => switch (source) {
  NutritionSource.usda => 'USDA',
  NutritionSource.aiEstimate => 'AI estimate',
  NutritionSource.userEntered => 'User-entered nutrition',
  NutritionSource.userCorrected => 'User-corrected nutrition',
};

String _categoryLabel(String value) =>
    value.isEmpty ? value : '${value[0].toUpperCase()}${value.substring(1)}';

String _formatNumber(double value) => value == value.roundToDouble()
    ? value.toInt().toString()
    : value.toStringAsFixed(1);
