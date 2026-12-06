import 'dart:io';

import 'package:firebase_ai/firebase_ai.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../data/food_item.dart';
import '../data/food_recognition_service.dart';
import '../data/meal_repository.dart';
import '../data/usda_food_service.dart';
import '../theme/app_theme.dart';
import '../widgets/pb_widgets.dart';
import 'usda_food_search_screen.dart';

class FoodScanScreen extends StatefulWidget {
  const FoodScanScreen({
    super.key,
    required this.userId,
    this.recognitionService,
    this.mealRepository,
    this.usdaFoodService,
    this.embedded = false,
  });

  final String userId;
  final FoodRecognitionService? recognitionService;
  final MealRepository? mealRepository;
  final UsdaFoodService? usdaFoodService;
  final bool embedded;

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
    final content = SafeArea(
      bottom: false,
      child: Column(
        children: [
          PbTopBar(
            title: 'Scan a meal',
            subtitle: 'Photograph one food, from above, in good light.',
            showBack: !widget.embedded,
          ),
          Expanded(
            child: PbScrollBody(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
              children: [
                _CaptureCard(
                  imagePath: _image?.path,
                  isAnalyzing: _isAnalyzing,
                  onTap: _isAnalyzing ? null : _showImageSources,
                ),
                const SizedBox(height: 12),
                PbSecondaryButton(
                  label: _image == null
                      ? 'Choose or take a photo'
                      : 'Retake or choose another',
                  icon: Icons.add_a_photo_outlined,
                  onPressed: _isAnalyzing ? null : _showImageSources,
                ),
                if (_items.isEmpty) ...[
                  const SizedBox(height: 10),
                  PbSecondaryButton(
                    label: 'Search USDA foods',
                    icon: Icons.manage_search,
                    onPressed: _searchUsdaFoods,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Verified nutrition from FoodData Central, or add your '
                    'own values.',
                    textAlign: TextAlign.center,
                    style: AppText.small,
                  ),
                ],
                if (_image != null) ...[
                  const SizedBox(height: 10),
                  PbPrimaryButton(
                    label: _isAnalyzing ? 'Identifying…' : 'Identify food',
                    icon: Icons.auto_awesome,
                    isLoading: _isAnalyzing,
                    onPressed: _isAnalyzing ? null : _analyze,
                  ),
                ],
                if (_isAnalyzing) ...[
                  const SizedBox(height: 14),
                  const LinearProgressIndicator(),
                  const SizedBox(height: 8),
                  Text(
                    'Identifying foods and estimating nutrition…',
                    style: AppText.small,
                  ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  PbMessageCard(message: _error!, isError: true),
                  if (_items.isEmpty) ...[
                    const SizedBox(height: 8),
                    PbSecondaryButton(
                      label: 'Search USDA foods instead',
                      icon: Icons.manage_search,
                      onPressed: _searchUsdaFoods,
                    ),
                  ],
                ],
                if (_hasAnalyzed && _items.isEmpty) ...[
                  const SizedBox(height: 12),
                  const PbMessageCard(
                    message:
                        'No food was identified. You can add food manually '
                        'below.',
                  ),
                ],
                if (_hasAnalyzed || _items.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  const PbSectionHeader(label: 'Review your meal'),
                  const SizedBox(height: 4),
                  Text(
                    'Nutrition source is labelled on each item. Adjust '
                    'servings to scale the per-serving values proportionally.',
                    style: AppText.small,
                  ),
                  const SizedBox(height: 12),
                  ..._items.asMap().entries.map(
                    (entry) => _FoodReviewCard(
                      item: entry.value,
                      onEdit: () => _editName(entry.key),
                      onEditNutrition: () => _editNutrition(entry.key),
                      onRemove: () =>
                          setState(() => _items.removeAt(entry.key)),
                      onServingsChanged: (value) =>
                          _updateServings(entry.key, value),
                    ),
                  ),
                  if (_items.isEmpty)
                    PbSecondaryButton(
                      label: 'Add food manually',
                      icon: Icons.add,
                      onPressed: _addFood,
                    )
                  else
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12, top: 4),
                      child: Text(
                        'This meal supports one food item. Remove it to '
                        'choose another.',
                        style: AppText.small,
                      ),
                    ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue: _category,
                    decoration: const InputDecoration(
                      labelText: 'Meal category',
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'breakfast',
                        child: Text('Breakfast'),
                      ),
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
                  PbPrimaryButton(
                    label: 'Confirm and save meal',
                    icon: Icons.check_rounded,
                    isLoading: _isSaving,
                    onPressed: _items.isEmpty || _isSaving ? null : _saveMeal,
                  ),
                ] else ...[
                  const SizedBox(height: 18),
                  PbSecondaryButton(
                    label: 'Add food manually instead',
                    icon: Icons.add,
                    onPressed: _items.isEmpty ? _addFood : null,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
    if (widget.embedded) return content;
    return Scaffold(backgroundColor: AppColors.background, body: content);
  }
}

class _CaptureCard extends StatelessWidget {
  const _CaptureCard({required this.isAnalyzing, this.imagePath, this.onTap});

  final String? imagePath;
  final bool isAnalyzing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final path = imagePath;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 232,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: AppColors.primarySoft,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AppColors.border),
        ),
        child: path == null
            ? Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const PbGhostMark(size: 62),
                  const SizedBox(height: 12),
                  Text('Add a meal photo', style: AppText.sectionTitle),
                  const SizedBox(height: 4),
                  Text(
                    'Camera or gallery · one food per meal',
                    style: AppText.small,
                  ),
                ],
              )
            : Stack(
                fit: StackFit.expand,
                children: [
                  Image.file(File(path), fit: BoxFit.cover),
                  if (isAnalyzing)
                    Container(
                      color: Colors.black.withValues(alpha: 0.28),
                      alignment: Alignment.center,
                      child: const CircularProgressIndicator(
                        color: Colors.white,
                      ),
                    ),
                ],
              ),
      ),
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
    final tone = switch (item.nutritionSource) {
      NutritionSource.usda => PbBadgeTone.neutral,
      NutritionSource.aiEstimate => PbBadgeTone.warning,
      NutritionSource.userEntered => PbBadgeTone.warning,
      NutritionSource.userCorrected => PbBadgeTone.neutral,
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: PbSurface(
        padding: const EdgeInsets.fromLTRB(14, 12, 8, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const PbMealThumb(size: 44),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.name, style: AppText.cardTitle),
                      const SizedBox(height: 4),
                      PbBadge(label: sourceLabel, tone: tone),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Edit food name',
                  visualDensity: VisualDensity.compact,
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined, size: 19),
                ),
                IconButton(
                  tooltip: 'Edit nutrition',
                  visualDensity: VisualDensity.compact,
                  onPressed: onEditNutrition,
                  icon: const Icon(Icons.tune, size: 19),
                ),
                IconButton(
                  tooltip: 'Remove food',
                  visualDensity: VisualDensity.compact,
                  onPressed: onRemove,
                  icon: const Icon(Icons.close, size: 19),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '${_formatNumber(item.servingAmount)} ${item.servingUnit} '
              'per serving',
              style: AppText.small,
            ),
            if (item.usdaDescription != null) ...[
              const SizedBox(height: 2),
              Text(
                '${item.usdaDataType ?? 'FoodData Central'} · '
                'FDC ${item.fdcId ?? 'unknown'}',
                style: AppText.small,
              ),
            ],
            const SizedBox(height: 8),
            Row(
              children: [
                Text('Servings', style: AppText.muted),
                const Spacer(),
                IconButton(
                  tooltip: 'Remove half a serving',
                  onPressed: item.servings <= 0.5
                      ? null
                      : () => onServingsChanged(item.servings - 0.5),
                  icon: const Icon(Icons.remove_circle_outline, size: 22),
                ),
                SizedBox(
                  width: 34,
                  child: Text(
                    _formatNumber(item.servings),
                    textAlign: TextAlign.center,
                    style: AppText.metricSmall,
                  ),
                ),
                IconButton(
                  tooltip: 'Add half a serving',
                  onPressed: item.servings >= 50
                      ? null
                      : () => onServingsChanged(item.servings + 0.5),
                  icon: const Icon(Icons.add_circle_outline, size: 22),
                ),
              ],
            ),
            const PbDivider(),
            const SizedBox(height: 10),
            PbMetricRow(
              calories: item.calories,
              protein: item.protein,
              carbohydrates: item.carbohydrates,
              fat: item.fat,
              calorieLabel: 'calories',
            ),
          ],
        ),
      ),
    );
  }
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
    return PbSurface(
      color: AppColors.primarySoft,
      borderColor: AppColors.primarySoft,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const PbSectionHeader(label: 'Meal total'),
          const SizedBox(height: 10),
          PbMetricRow(
            calories: calories,
            protein: protein,
            carbohydrates: carbohydrates,
            fat: fat,
          ),
        ],
      ),
    );
  }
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
