import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../data/meal_photo_store.dart';
import '../data/meal_record.dart';
import '../data/meal_repository.dart';
import '../theme/app_theme.dart';
import '../widgets/pb_widgets.dart';
import 'meal_detail_screen.dart';

const _mealCategories = <String>['breakfast', 'lunch', 'dinner', 'snack'];

class MealHistoryScreen extends StatefulWidget {
  const MealHistoryScreen({
    super.key,
    required this.userId,
    required this.mealRepository,
    this.pageSize = MealRepository.defaultHistoryPageSize,
    this.refreshToken = 0,
    this.onScanMeal,
  }) : assert(pageSize > 0);

  final String userId;
  final MealRepository mealRepository;
  final int pageSize;
  final int refreshToken;
  final VoidCallback? onScanMeal;

  @override
  State<MealHistoryScreen> createState() => _MealHistoryScreenState();
}

class _MealHistoryScreenState extends State<MealHistoryScreen> {
  List<MealRecord> _meals = const <MealRecord>[];
  QueryDocumentSnapshot<Map<String, dynamic>>? _lastDocument;
  DateTime? _selectedDay;
  String? _selectedCategory;
  bool _hasMore = false;
  bool _isInitialLoading = true;
  bool _isLoadingMore = false;
  String? _error;

  List<MealRecord> get _visibleMeals {
    final category = _selectedCategory;
    if (category == null) return _meals;
    return _meals
        .where((meal) => meal.category == category)
        .toList(growable: false);
  }

  @override
  void initState() {
    super.initState();
    _loadFirstPage();
  }

  @override
  void didUpdateWidget(covariant MealHistoryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.userId != widget.userId ||
        oldWidget.mealRepository != widget.mealRepository ||
        oldWidget.pageSize != widget.pageSize ||
        oldWidget.refreshToken != widget.refreshToken) {
      if (oldWidget.userId != widget.userId) {
        _selectedDay = null;
        _selectedCategory = null;
      }
      _meals = const <MealRecord>[];
      _lastDocument = null;
      _hasMore = false;
      _isInitialLoading = true;
      _error = null;
      _loadFirstPage();
    }
  }

  Future<void> _loadFirstPage() async {
    try {
      final page = await widget.mealRepository.fetchHistoryPage(
        uid: widget.userId,
        pageSize: widget.pageSize,
        day: _selectedDay,
      );
      if (!mounted) return;
      setState(() {
        _meals = page.meals;
        _lastDocument = page.lastDocument;
        _hasMore = page.hasMore;
        _error = null;
      });
    } on Exception catch (error) {
      if (mounted) {
        setState(() => _error = 'Unable to load meal history: $error');
      }
    } finally {
      if (mounted) setState(() => _isInitialLoading = false);
    }
  }

  Future<void> _loadMore() async {
    final lastDocument = _lastDocument;
    if (_isLoadingMore || !_hasMore || lastDocument == null) return;

    setState(() => _isLoadingMore = true);
    try {
      final page = await widget.mealRepository.fetchHistoryPage(
        uid: widget.userId,
        pageSize: widget.pageSize,
        startAfter: lastDocument,
        day: _selectedDay,
      );
      if (!mounted) return;
      setState(() {
        _meals = [..._meals, ...page.meals];
        _lastDocument = page.lastDocument;
        _hasMore = page.hasMore;
        _error = null;
      });
    } on Exception catch (error) {
      if (mounted) {
        setState(() => _error = 'Unable to load more meals: $error');
      }
    } finally {
      if (mounted) setState(() => _isLoadingMore = false);
    }
  }

  Future<void> _applyDay(DateTime? day) async {
    setState(() {
      _selectedDay = day == null
          ? null
          : DateTime(day.year, day.month, day.day);
      _meals = const <MealRecord>[];
      _lastDocument = null;
      _hasMore = false;
      _isInitialLoading = true;
      _error = null;
    });
    await _loadFirstPage();
  }

  Future<void> _pickDay() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDay ?? today,
      firstDate: DateTime(2020),
      lastDate: today,
      helpText: 'Filter meals by date',
    );
    if (picked == null || !mounted) return;
    await _applyDay(picked);
  }

  Future<void> _openMeal(MealRecord meal) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => MealDetailScreen(
          userId: widget.userId,
          meal: meal,
          mealRepository: widget.mealRepository,
        ),
      ),
    );
    if (!mounted) return;
    await _loadFirstPage();
  }

  String get _emptyMessage {
    if (_meals.isEmpty) {
      final day = _selectedDay;
      if (day != null) {
        return 'No meals recorded on ${DateFormat('d MMM yyyy').format(day)}.';
      }
      return 'Save a meal from the Scan tab to see it here.';
    }
    final category = _selectedCategory;
    final label = category == null ? 'matching' : _categoryLabel(category);
    return _hasMore
        ? 'No $label meals in the loaded history yet. Load more to search '
              'further back.'
        : 'No $label meals in your history.';
  }

  bool get _showOnboardingEmpty =>
      _meals.isEmpty && _selectedDay == null && _selectedCategory == null;

  @override
  Widget build(BuildContext context) {
    if (_isInitialLoading) {
      return const Scaffold(
        backgroundColor: AppColors.background,
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final visibleMeals = _visibleMeals;

    return PbPageScaffold(
      title: 'Meal history',
      subtitle: 'Newest first. Pull down to refresh.',
      onRefresh: _loadFirstPage,
      children: [
        _HistoryFilters(
          selectedDay: _selectedDay,
          selectedCategory: _selectedCategory,
          onPickDay: _pickDay,
          onClearDay: () => _applyDay(null),
          onCategoryChanged: (category) {
            setState(() => _selectedCategory = category);
          },
        ),
        const SizedBox(height: 12),
        Text(
          'The category filter applies to the meals loaded so far. Load more '
          'to search further back.',
          style: AppText.small,
        ),
        const SizedBox(height: 16),
        if (_error != null) ...[
          PbMessageCard(message: _error!, isError: true),
          const SizedBox(height: 8),
          PbSecondaryButton(
            label: 'Retry',
            icon: Icons.refresh,
            onPressed: _loadFirstPage,
          ),
          const SizedBox(height: 12),
        ],
        if (visibleMeals.isEmpty)
          if (_error == null)
            _showOnboardingEmpty
                ? PbEmptyState(
                    icon: Icons.restaurant_outlined,
                    title: 'No meals yet',
                    message: _emptyMessage,
                    action: widget.onScanMeal == null
                        ? null
                        : SizedBox(
                            width: 180,
                            child: PbPrimaryButton(
                              label: 'Scan a meal',
                              icon: Icons.photo_camera_outlined,
                              onPressed: widget.onScanMeal,
                            ),
                          ),
                  )
                : PbEmptyState(
                    compact: true,
                    icon: Icons.filter_alt_off_outlined,
                    title: 'No matching meals',
                    message: _emptyMessage,
                  )
          else
            const SizedBox.shrink()
        else
          for (final group in _groupByDay(visibleMeals))
            _DayGroup(
              userId: widget.userId,
              day: group.key,
              meals: group.value,
              onOpenMeal: _openMeal,
            ),
        if (_hasMore) ...[
          const SizedBox(height: 8),
          PbSecondaryButton(
            label: _isLoadingMore ? 'Loading…' : 'Load more meals',
            icon: Icons.expand_more,
            onPressed: _isLoadingMore ? null : _loadMore,
          ),
        ],
        const SizedBox(height: 8),
      ],
    );
  }

  List<MapEntry<DateTime?, List<MealRecord>>> _groupByDay(
    List<MealRecord> meals,
  ) {
    final groups = <DateTime?, List<MealRecord>>{};
    for (final meal in meals) {
      final createdAt = meal.createdAt?.toLocal();
      final key = createdAt == null
          ? null
          : DateTime(createdAt.year, createdAt.month, createdAt.day);
      groups.putIfAbsent(key, () => <MealRecord>[]).add(meal);
    }
    return groups.entries.toList(growable: false);
  }
}

class _DayGroup extends StatelessWidget {
  const _DayGroup({
    required this.userId,
    required this.day,
    required this.meals,
    required this.onOpenMeal,
  });

  final String userId;
  final DateTime? day;
  final List<MealRecord> meals;
  final ValueChanged<MealRecord> onOpenMeal;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 6, top: 2),
            child: Text(_dayLabel(day), style: AppText.label),
          ),
          PbSurface(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            child: Column(
              children: [
                for (var index = 0; index < meals.length; index++) ...[
                  _MealHistoryRow(
                    userId: userId,
                    meal: meals[index],
                    onTap: () => onOpenMeal(meals[index]),
                  ),
                  if (index != meals.length - 1)
                    const PbDivider(indent: 12, endIndent: 12),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _dayLabel(DateTime? day) {
    if (day == null) return 'SAVING';
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final difference = today.difference(day).inDays;
    if (difference == 0) return 'TODAY';
    if (difference == 1) return 'YESTERDAY';
    return DateFormat('EEE, d MMM yyyy').format(day).toUpperCase();
  }
}

class _MealHistoryRow extends StatelessWidget {
  const _MealHistoryRow({
    required this.userId,
    required this.meal,
    required this.onTap,
  });

  final String userId;
  final MealRecord meal;
  final VoidCallback onTap;

  Future<File?>? get _photo {
    final mealId = meal.mealId;
    if (mealId == null) return null;
    return MealPhotoStore.instance.photo(uid: userId, mealId: mealId);
  }

  @override
  Widget build(BuildContext context) {
    final foodNames = meal.foodNames.isEmpty
        ? _categoryLabel(meal.category)
        : meal.foodNames.join(', ');
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      leading: PbMealThumb(icon: _categoryIcon(meal.category), photo: _photo),
      title: Text(
        foodNames,
        style: AppText.cardTitle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        '${_categoryLabel(meal.category)} · '
        '${_formatNumber(meal.calories)} kcal · '
        '${_formatNumber(meal.protein)}g protein',
        style: AppText.small,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}

class _HistoryFilters extends StatelessWidget {
  const _HistoryFilters({
    required this.selectedDay,
    required this.selectedCategory,
    required this.onPickDay,
    required this.onClearDay,
    required this.onCategoryChanged,
  });

  final DateTime? selectedDay;
  final String? selectedCategory;
  final VoidCallback onPickDay;
  final VoidCallback onClearDay;
  final ValueChanged<String?> onCategoryChanged;

  @override
  Widget build(BuildContext context) {
    final day = selectedDay;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            OutlinedButton.icon(
              key: const Key('history-date-filter'),
              onPressed: onPickDay,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 42),
                padding: const EdgeInsets.symmetric(horizontal: 14),
              ),
              icon: const Icon(Icons.calendar_today_outlined, size: 17),
              label: Text(
                day == null
                    ? 'All dates'
                    : DateFormat('d MMM yyyy').format(day),
              ),
            ),
            if (day != null)
              IconButton(
                key: const Key('history-clear-date'),
                tooltip: 'Clear date filter',
                onPressed: onClearDay,
                icon: const Icon(Icons.close, size: 20),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            PbChoiceChip(
              chipKey: const Key('history-category-all'),
              label: 'All',
              selected: selectedCategory == null,
              onSelected: () => onCategoryChanged(null),
            ),
            for (final category in _mealCategories)
              PbChoiceChip(
                chipKey: Key('history-category-$category'),
                label: _categoryLabel(category),
                selected: selectedCategory == category,
                onSelected: () {
                  onCategoryChanged(
                    selectedCategory == category ? null : category,
                  );
                },
              ),
          ],
        ),
      ],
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

String _categoryLabel(String value) =>
    value.isEmpty ? value : '${value[0].toUpperCase()}${value.substring(1)}';

String _formatNumber(double value) => value == value.roundToDouble()
    ? value.toInt().toString()
    : value.toStringAsFixed(1);
