import 'dart:io';

import 'package:firebase_ai/firebase_ai.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../data/food_item.dart';
import '../data/food_recognition_service.dart';
import '../data/meal_repository.dart';
import '../data/usda_food_service.dart';
import 'usda_food_search_screen.dart';

class FoodScanScreen extends StatefulWidget {
  const FoodScanScreen({
    super.key,
    required this.userId,
    this.recognitionService,
    this.mealRepository,
    this.usdaFoodService,
  });

  final String userId;
  final FoodRecognitionService? recognitionService;
  final MealRepository? mealRepository;
  final UsdaFoodService? usdaFoodService;

  @override
  State<FoodScanScreen> createState() => _FoodScanScreenState();
}

class _FoodScanScreenState extends State<FoodScanScreen> {
  final _picker = ImagePicker();
  late final FoodRecognitionService _recognitionService;
  late final MealRepository _mealRepository;
  late final UsdaFoodService _usdaFoodService;
  late final bool _ownsUsdaFoodService;
  XFile? _image;
  List<FoodItem> _items = [];
  String _category = 'snack';
  String? _error;
  bool _isAnalyzing = false;
  bool _isSaving = false;
  bool _hasAnalyzed = false;

  @override
  void initState() {
    super.initState();
    _recognitionService = widget.recognitionService ?? FoodRecognitionService();
    _mealRepository = widget.mealRepository ?? MealRepository();
    _ownsUsdaFoodService = widget.usdaFoodService == null;
    _usdaFoodService = widget.usdaFoodService ?? UsdaFoodService();
  }

  @override
  void dispose() {
    if (_ownsUsdaFoodService) _usdaFoodService.close();
    super.dispose();
  }

  Future<void> _chooseImage(ImageSource source) async {
    try {
      final image = await _picker.pickImage(
        source: source,
        imageQuality: 85,
        maxWidth: 1800,
      );
      if (image == null || !mounted) return;
      setState(() {
        _image = image;
        _items = [];
        _error = null;
        _hasAnalyzed = false;
      });
    } on PlatformException catch (error) {
      if (mounted) {
        setState(() => _error = 'Unable to select an image: ${error.message}');
      }
    } on Exception catch (error) {
      if (mounted) setState(() => _error = 'Unable to select an image: $error');
    }
  }

  Future<void> _showImageSources() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take a photo'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
          ],
        ),
      ),
    );
    if (source != null && mounted) await _chooseImage(source);
  }

  Future<void> _analyze() async {
    final image = _image;
    if (image == null) return;
    final mimeType = _mimeTypeFor(image.path);
    if (mimeType == null) {
      setState(() => _error = 'This image format is not supported.');
      return;
    }

    setState(() {
      _isAnalyzing = true;
      _error = null;
      _items = [];
    });
    try {
      final items = await _recognitionService.analyze(
        imageBytes: await image.readAsBytes(),
        mimeType: mimeType,
      );
      if (!mounted) return;
      setState(() {
        _items = items;
        _hasAnalyzed = true;
      });
    } on FirebaseAIException catch (error) {
      if (mounted) {
        setState(() => _error = _analysisErrorMessage(error));
      }
    } on FormatException catch (error) {
      if (mounted) setState(() => _error = 'Food analysis failed: $error');
    } on Exception catch (error) {
      if (mounted) setState(() => _error = 'Food analysis failed: $error');
    } finally {
      if (mounted) setState(() => _isAnalyzing = false);
    }
  }

  String _analysisErrorMessage(FirebaseAIException error) {
    final message = error.message;
    if (message.contains('App attestation failed') ||
        message.contains('App Check') ||
        message.contains('403')) {
      return 'Food analysis is unavailable because Firebase App Check '
          'rejected this build. Register this build\'s App Check debug token '
          '(Firebase Console > App Check > Apps > Manage debug tokens) or '
          'rebuild with --dart-define=APP_CHECK_DEBUG_TOKEN=<token>, then '
          'try again.';
    }
    if (message.toLowerCase().contains('quota')) {
      return 'Food analysis quota exceeded. Wait a little and try again.';
    }
    return 'Food analysis failed: $message';
  }

  String? _mimeTypeFor(String path) {
    final extension = path.split('.').last.toLowerCase();
    return switch (extension) {
      'jpg' || 'jpeg' => 'image/jpeg',
      'png' => 'image/png',
      'webp' => 'image/webp',
      'heic' => 'image/heic',
      'heif' => 'image/heif',
      _ => null,
    };
  }

  Future<void> _editName(int index) async {
    final item = _items[index];
    final controller = TextEditingController(text: item.name);
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Edit food name'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Food name'),
          textCapitalization: TextCapitalization.sentences,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.isEmpty || !mounted) return;
    setState(() => _items[index] = item.copyWith(name: name));
  }

  Future<void> _editNutrition(int index) async {
    final item = _items[index];
    final updatedItem = await showDialog<FoodItem>(
      context: context,
      builder: (context) => _EditNutritionDialog(item: item),
    );
    if (updatedItem != null && mounted) {
      setState(() => _items[index] = updatedItem);
    }
  }

  Future<void> _addFood() async {
    if (_items.isNotEmpty) {
      setState(() => _error = 'Only one food item can be saved per meal.');
      return;
    }
    final item = await showDialog<FoodItem>(
      context: context,
      builder: (context) => const _ManualFoodDialog(),
    );
    if (item != null && mounted) {
      setState(() {
        _items = [..._items, item];
        _error = null;
      });
    }
  }

  Future<void> _searchUsdaFoods() async {
    if (_items.isNotEmpty) {
      setState(() => _error = 'Only one food item can be saved per meal.');
      return;
    }
    final item = await Navigator.of(context).push<FoodItem>(
      MaterialPageRoute<FoodItem>(
        builder: (_) => UsdaFoodSearchScreen(foodService: _usdaFoodService),
      ),
    );
    if (item != null && mounted) {
      setState(() {
        _items = [..._items, item];
        _error = null;
        _hasAnalyzed = true;
      });
    }
  }

  void _updateServings(int index, double servings) {
    setState(() {
      _items[index] = _items[index].copyWith(servings: servings);
    });
  }

  Future<void> _saveMeal() async {
    if (_items.isEmpty) return;
    setState(() {
      _isSaving = true;
      _error = null;
    });
    try {
      await _mealRepository.saveMeal(
        uid: widget.userId,
        category: _category,
        items: _items,
      );
      if (!mounted) return;
      setState(() {
        _image = null;
        _items = [];
        _hasAnalyzed = false;
      });
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Meal saved.')));
    } on Exception catch (error) {
      if (mounted) setState(() => _error = 'Unable to save this meal: $error');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          'Scan your food',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 6),
        Text(
          'Take a photo or choose one from your gallery. Each meal supports '
          'one food item; record other foods as separate meals.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 18),
        if (_image == null)
          Container(
            height: 220,
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Center(
              child: Icon(Icons.restaurant_outlined, size: 64),
            ),
          )
        else
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Image.file(
              File(_image!.path),
              height: 260,
              fit: BoxFit.cover,
            ),
          ),
        const SizedBox(height: 14),
        OutlinedButton.icon(
          onPressed: _isAnalyzing ? null : _showImageSources,
          icon: const Icon(Icons.add_a_photo_outlined),
          label: Text(
            _image == null ? 'Choose or take a photo' : 'Change photo',
          ),
        ),
        const SizedBox(height: 8),
        if (_items.isEmpty)
          OutlinedButton.icon(
            onPressed: _searchUsdaFoods,
            icon: const Icon(Icons.manage_search),
            label: const Text('Search USDA foods'),
          ),
        if (_items.isEmpty) ...[
          const SizedBox(height: 4),
          const Text(
            'Verified nutrition from FoodData Central, or add your own values.',
            textAlign: TextAlign.center,
          ),
        ],
        if (_image != null) ...[
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: _isAnalyzing ? null : _analyze,
            icon: _isAnalyzing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.auto_awesome),
            label: Text(_isAnalyzing ? 'Analyzing…' : 'Analyze food'),
          ),
        ],
        if (_isAnalyzing) ...[
          const SizedBox(height: 14),
          const LinearProgressIndicator(),
          const SizedBox(height: 8),
          const Text('Identifying foods and estimating nutrition…'),
        ],
        if (_error != null) ...[
          const SizedBox(height: 12),
          _MessageCard(message: _error!, isError: true),
          if (_items.isEmpty) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _searchUsdaFoods,
              icon: const Icon(Icons.manage_search),
              label: const Text('Search USDA foods instead'),
            ),
          ],
        ],
        if (_hasAnalyzed && _items.isEmpty) ...[
          const SizedBox(height: 12),
          const _MessageCard(
            message: 'No food was identified. You can add food manually below.',
          ),
        ],
        if (_hasAnalyzed || _items.isNotEmpty) ...[
          const SizedBox(height: 22),
          Text(
            'Review your meal',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 5),
          const Text(
            'Nutrition source is labeled on each item. Adjust servings to '
            'scale the per-serving values proportionally.',
          ),
          const SizedBox(height: 12),
          ..._items.asMap().entries.map(
            (entry) => _FoodReviewCard(
              item: entry.value,
              onEdit: () => _editName(entry.key),
              onEditNutrition: () => _editNutrition(entry.key),
              onRemove: () => setState(() => _items.removeAt(entry.key)),
              onServingsChanged: (value) => _updateServings(entry.key, value),
            ),
          ),
          if (_items.isEmpty)
            OutlinedButton.icon(
              onPressed: _addFood,
              icon: const Icon(Icons.add),
              label: const Text('Add food manually'),
            )
          else
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: Text(
                'This meal supports one food item. Remove it to choose another.',
              ),
            ),
          const SizedBox(height: 14),
          DropdownButtonFormField<String>(
            initialValue: _category,
            decoration: const InputDecoration(
              labelText: 'Meal category',
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(value: 'breakfast', child: Text('Breakfast')),
              DropdownMenuItem(value: 'lunch', child: Text('Lunch')),
              DropdownMenuItem(value: 'dinner', child: Text('Dinner')),
              DropdownMenuItem(value: 'snack', child: Text('Snack')),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _category = value);
            },
          ),
          const SizedBox(height: 14),
          if (_items.isNotEmpty) _NutritionTotals(items: _items),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _items.isEmpty || _isSaving ? null : _saveMeal,
            child: _isSaving
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Confirm and save meal'),
          ),
        ] else ...[
          const SizedBox(height: 18),
          OutlinedButton.icon(
            onPressed: _items.isEmpty ? _addFood : null,
            icon: const Icon(Icons.add),
            label: const Text('Add food manually instead'),
          ),
        ],
      ],
    );
  }
}

class _FoodReviewCard extends StatelessWidget {
  const _FoodReviewCard({
    required this.item,
    required this.onEdit,
    required this.onEditNutrition,
    required this.onRemove,
    required this.onServingsChanged,
  });

  final FoodItem item;
  final VoidCallback onEdit;
  final VoidCallback onEditNutrition;
  final VoidCallback onRemove;
  final ValueChanged<double> onServingsChanged;

  @override
  Widget build(BuildContext context) {
    final sourceLabel = switch (item.nutritionSource) {
      NutritionSource.usda => 'USDA',
      NutritionSource.aiEstimate => 'AI estimate',
      NutritionSource.userEntered => 'User-entered nutrition',
      NutritionSource.userCorrected => 'User-corrected nutrition',
    };
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    item.name,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  tooltip: 'Edit food name',
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined),
                ),
                IconButton(
                  tooltip: 'Edit nutrition',
                  onPressed: onEditNutrition,
                  icon: const Icon(Icons.tune),
                ),
                IconButton(
                  tooltip: 'Remove food',
                  onPressed: onRemove,
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            Text(
              '$sourceLabel · ${_formatNumber(item.servingAmount)} '
              '${item.servingUnit} per serving',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (item.usdaDescription != null) ...[
              const SizedBox(height: 3),
              Text(
                '${item.usdaDataType ?? 'FoodData Central'} · '
                'FDC ${item.fdcId ?? 'unknown'}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            Row(
              children: [
                const Text('Servings'),
                IconButton(
                  tooltip: 'Remove half a serving',
                  onPressed: item.servings <= 0.5
                      ? null
                      : () => onServingsChanged(item.servings - 0.5),
                  icon: const Icon(Icons.remove_circle_outline),
                ),
                Text(_formatNumber(item.servings)),
                IconButton(
                  tooltip: 'Add half a serving',
                  onPressed: item.servings >= 50
                      ? null
                      : () => onServingsChanged(item.servings + 0.5),
                  icon: const Icon(Icons.add_circle_outline),
                ),
              ],
            ),
            Wrap(
              spacing: 12,
              runSpacing: 4,
              children: [
                _NutrientValue(
                  label: 'Calories',
                  value: item.calories,
                  unit: 'kcal',
                ),
                _NutrientValue(
                  label: 'Protein',
                  value: item.protein,
                  unit: 'g',
                ),
                _NutrientValue(
                  label: 'Carbs',
                  value: item.carbohydrates,
                  unit: 'g',
                ),
                _NutrientValue(label: 'Fat', value: item.fat, unit: 'g'),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _NutrientValue extends StatelessWidget {
  const _NutrientValue({
    required this.label,
    required this.value,
    required this.unit,
  });

  final String label;
  final double value;
  final String unit;

  @override
  Widget build(BuildContext context) => Text(
    '$label ${_formatNumber(value)}$unit',
    style: Theme.of(context).textTheme.bodyMedium,
  );
}

class _NutritionTotals extends StatelessWidget {
  const _NutritionTotals({required this.items});

  final List<FoodItem> items;

  @override
  Widget build(BuildContext context) {
    final calories = items.fold<double>(
      0,
      (total, item) => total + item.calories,
    );
    final protein = items.fold<double>(
      0,
      (total, item) => total + item.protein,
    );
    final carbohydrates = items.fold<double>(
      0,
      (total, item) => total + item.carbohydrates,
    );
    final fat = items.fold<double>(0, (total, item) => total + item.fat);
    return _MessageCard(
      message:
          'Meal total  ${_formatNumber(calories)} kcal · '
          '${_formatNumber(protein)}g protein · '
          '${_formatNumber(carbohydrates)}g carbs · '
          '${_formatNumber(fat)}g fat',
    );
  }
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({required this.message, this.isError = false});

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) => Container(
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
    title: const Text('Add food'),
    content: SingleChildScrollView(
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _nameController,
              decoration: const InputDecoration(labelText: 'Food name'),
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Enter a food name.'
                  : null,
            ),
            const SizedBox(height: 8),
            const Text(
              'Enter nutrition per serving. These values are user-entered; '
              'USDA FoodData Central is not configured.',
            ),
            _numericField(_caloriesController, 'Calories (kcal)'),
            _numericField(_proteinController, 'Protein (g)'),
            _numericField(_carbohydratesController, 'Carbohydrates (g)'),
            _numericField(_fatController, 'Fat (g)'),
          ],
        ),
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

  Widget _numericField(TextEditingController controller, String label) =>
      TextFormField(
        controller: controller,
        decoration: InputDecoration(labelText: label),
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        validator: _validateNumber,
      );
}

class _EditNutritionDialog extends StatefulWidget {
  const _EditNutritionDialog({required this.item});

  final FoodItem item;

  @override
  State<_EditNutritionDialog> createState() => _EditNutritionDialogState();
}

class _EditNutritionDialogState extends State<_EditNutritionDialog> {
  final _formKey = GlobalKey<FormState>();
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

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(
      context,
      widget.item.copyWith(
        caloriesPerServing: _value(_caloriesController),
        proteinPerServing: _value(_proteinController),
        carbohydratesPerServing: _value(_carbohydratesController),
        fatPerServing: _value(_fatController),
        nutritionSource: NutritionSource.userCorrected,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Correct nutrition'),
    content: SingleChildScrollView(
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Edit values per ${_formatNumber(widget.item.servingAmount)} '
              '${widget.item.servingUnit}. Serving quantity scales these '
              'values proportionally.',
            ),
            _numericField(_caloriesController, 'Calories (kcal)'),
            _numericField(_proteinController, 'Protein (g)'),
            _numericField(_carbohydratesController, 'Carbohydrates (g)'),
            _numericField(_fatController, 'Fat (g)'),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: _save, child: const Text('Save correction')),
    ],
  );

  Widget _numericField(TextEditingController controller, String label) =>
      TextFormField(
        controller: controller,
        decoration: InputDecoration(labelText: label),
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        validator: _validateNumber,
      );
}

String _formatNumber(double value) => value == value.roundToDouble()
    ? value.toInt().toString()
    : value.toStringAsFixed(1);
