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
  late String _savedCategory = widget.meal.category;
  late String _selectedCategory = widget.meal.category;
  bool _isSaving = false;
  bool _isDeleting = false;
  String? _error;

  bool get _canEditCategory =>
      widget.meal.mealId != null && widget.meal.items.length == 1;

  String get _editRestriction {
    if (widget.meal.items.length > 1) {
      return 'This older meal contains multiple food items. You can view and '
          'delete it, but its category cannot be edited.';
    }
    if (widget.meal.mealId == null) {
      return 'This meal cannot be edited because it has no saved document ID.';
    }
    return 'This meal cannot be edited.';
  }

  Future<void> _saveCategory() async {
    final mealId = widget.meal.mealId;
    if (mealId == null || _selectedCategory == _savedCategory || _isSaving) {
      return;
    }

    setState(() {
      _isSaving = true;
      _error = null;
    });
    try {
      await widget.mealRepository.updateMealCategory(
        uid: widget.userId,
        mealId: mealId,
        category: _selectedCategory,
      );
      if (!mounted) return;
      setState(() => _savedCategory = _selectedCategory);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Meal category updated.')));
    } on Exception catch (error) {
      if (mounted) {
        setState(() => _error = 'Unable to update this meal: $error');
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _deleteMeal() async {
    final mealId = widget.meal.mealId;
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
          _MealSummary(meal: widget.meal, category: _savedCategory),
          if (_error != null) ...[
            const SizedBox(height: 12),
            _DetailMessage(message: _error!, isError: true),
          ],
          const SizedBox(height: 24),
          Text(
            widget.meal.items.length == 1 ? 'Food item' : 'Food items',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          if (widget.meal.items.isEmpty)
            const _DetailMessage(message: 'This meal has no saved food items.')
          else
            ...widget.meal.items.map((item) => _MealItemCard(item: item)),
          const SizedBox(height: 24),
          if (_canEditCategory) ...[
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
              onChanged: _isSaving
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
              onPressed: _isSaving || _selectedCategory == _savedCategory
                  ? null
                  : _saveCategory,
              icon: _isSaving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save_outlined),
              label: Text(_isSaving ? 'Saving…' : 'Save category'),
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
