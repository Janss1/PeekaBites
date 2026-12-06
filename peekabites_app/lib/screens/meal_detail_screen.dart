import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../data/food_item.dart';
import '../data/meal_record.dart';
import '../data/meal_repository.dart';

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
    return Scaffold(
      appBar: AppBar(title: const Text('Meal details')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _MealSummary(meal: _meal, category: _savedCategory),
          if (_error != null) ...[
            const SizedBox(height: 12),
            _DetailMessage(message: _error!, isError: true),
          ],
          const SizedBox(height: 24),
          Text(
            _meal.items.length == 1 ? 'Food item' : 'Food items',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          if (_meal.items.isEmpty)
            const _DetailMessage(message: 'This meal has no saved food items.')
          else
            ..._meal.items.map((item) => _MealItemCard(item: item)),
          if (_canEdit) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              key: const Key('edit-meal-item'),
              onPressed: _isSavingItem ? null : _editItem,
              icon: _isSavingItem
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.edit_outlined),
              label: Text(_isSavingItem ? 'Saving…' : 'Edit food details'),
            ),
          ],
          const SizedBox(height: 24),
          if (_canEdit) ...[
            Text(
              'Meal category',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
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
            FilledButton.icon(
              key: const Key('save-meal-category'),
              onPressed:
                  _isSavingCategory || _selectedCategory == _savedCategory
                  ? null
                  : _saveCategory,
              icon: _isSavingCategory
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save_outlined),
              label: Text(_isSavingCategory ? 'Saving…' : 'Save category'),
            ),
          ] else
            _DetailMessage(message: _editRestriction),
          const SizedBox(height: 28),
          OutlinedButton.icon(
            key: const Key('delete-meal'),
            onPressed: _isDeleting ? null : _deleteMeal,
            style: OutlinedButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
              side: BorderSide(color: Theme.of(context).colorScheme.error),
            ),
            icon: _isDeleting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.delete_outline),
            label: Text(_isDeleting ? 'Deleting…' : 'Delete meal'),
          ),
        ],
      ),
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
    title: const Text('Edit food details'),
    content: SingleChildScrollView(
      child: Form(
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
            const SizedBox(height: 8),
            const Text(
              'Nutrition is per serving. Serving quantity scales these values '
              'proportionally.',
            ),
            TextFormField(
              key: const Key('edit-meal-servings'),
              controller: _servingsController,
              decoration: InputDecoration(
                labelText:
                    'Servings (${_formatNumber(widget.item.servingAmount)} '
                    '${widget.item.servingUnit} each)',
              ),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              validator: _validateServings,
            ),
            _numericField(
              _caloriesController,
              'Calories per serving (kcal)',
              const Key('edit-meal-calories'),
            ),
            _numericField(
              _proteinController,
              'Protein per serving (g)',
              const Key('edit-meal-protein'),
            ),
            _numericField(
              _carbohydratesController,
              'Carbohydrates per serving (g)',
              const Key('edit-meal-carbohydrates'),
            ),
            _numericField(
              _fatController,
              'Fat per serving (g)',
              const Key('edit-meal-fat'),
            ),
          ],
        ),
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
        child: const Text('Save changes'),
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
  const _MealSummary({required this.meal, required this.category});

  final MealRecord meal;
  final String category;

  @override
  Widget build(BuildContext context) {
    return Card(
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
                    _categoryLabel(category),
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                ),
                Text(
                  '${_formatNumber(meal.calories)} kcal',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              meal.createdAt == null
                  ? 'Saving…'
                  : DateFormat('EEEE, d MMM yyyy · h:mm a')
                        .format(meal.createdAt!.toLocal()),
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const Divider(height: 24),
            Wrap(
              spacing: 16,
              runSpacing: 8,
              children: [
                _Nutrient(label: 'Protein', value: meal.protein),
                _Nutrient(label: 'Carbs', value: meal.carbohydrates),
                _Nutrient(label: 'Fat', value: meal.fat),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MealItemCard extends StatelessWidget {
  const _MealItemCard({required this.item});

  final FoodItem item;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(item.name, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 2),
            Text(
              '${_sourceLabel(item.nutritionSource)} · '
              '${_formatNumber(item.servingAmount)} ${item.servingUnit} '
              'per serving',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 4),
            Text('${_formatNumber(item.servings)} servings'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 16,
              runSpacing: 8,
              children: [
                _Nutrient(
                  label: 'Calories',
                  value: item.calories,
                  unit: ' kcal',
                ),
                _Nutrient(label: 'Protein', value: item.protein),
                _Nutrient(label: 'Carbs', value: item.carbohydrates),
                _Nutrient(label: 'Fat', value: item.fat),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Nutrient extends StatelessWidget {
  const _Nutrient({required this.label, required this.value, this.unit = ' g'});

  final String label;
  final double value;
  final String unit;

  @override
  Widget build(BuildContext context) => Text(
    '$label ${_formatNumber(value)}$unit',
    style: Theme.of(context).textTheme.bodyMedium,
  );
}

class _DetailMessage extends StatelessWidget {
  const _DetailMessage({required this.message, this.isError = false});

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: isError
          ? Theme.of(context).colorScheme.errorContainer
          : Theme.of(context).colorScheme.secondaryContainer,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Text(message),
  );
}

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
