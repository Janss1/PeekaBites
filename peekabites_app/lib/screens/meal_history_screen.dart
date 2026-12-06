import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../data/meal_record.dart';
import '../data/meal_repository.dart';
import 'meal_detail_screen.dart';

const _mealCategories = <String>['breakfast', 'lunch', 'dinner', 'snack'];

class MealHistoryScreen extends StatefulWidget {
  const MealHistoryScreen({
    super.key,
    required this.userId,
    required this.mealRepository,
    this.pageSize = MealRepository.defaultHistoryPageSize,
    this.refreshToken = 0,
  }) : assert(pageSize > 0);

  final String userId;
  final MealRepository mealRepository;
  final int pageSize;
  final int refreshToken;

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
      return 'No meals yet. Save a meal from the Scan tab to see it here.';
    }
    final category = _selectedCategory;
    final label = category == null ? 'matching' : _categoryLabel(category);
    return _hasMore
        ? 'No $label meals in the loaded history yet. Load more to search '
              'further back.'
        : 'No $label meals in your history.';
  }

  @override
  Widget build(BuildContext context) {
    if (_isInitialLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    final visibleMeals = _visibleMeals;

    return RefreshIndicator(
      onRefresh: _loadFirstPage,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Meal history',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 4),
          Text(
            'Newest first. Meals saved before the one-item limit can be viewed '
            'and deleted, but not edited.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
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
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          if (_error != null) ...[
            _HistoryMessage(message: _error!, isError: true),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _loadFirstPage,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            ),
            const SizedBox(height: 12),
          ],
          if (visibleMeals.isEmpty)
            _error == null
                ? _HistoryMessage(message: _emptyMessage)
                : const SizedBox.shrink()
          else
            ...visibleMeals.map(
              (meal) =>
                  _MealHistoryCard(meal: meal, onTap: () => _openMeal(meal)),
            ),
          if (_hasMore) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _isLoadingMore ? null : _loadMore,
              icon: _isLoadingMore
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.expand_more),
              label: Text(_isLoadingMore ? 'Loading…' : 'Load more meals'),
            ),
          ],
        ],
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
              icon: const Icon(Icons.calendar_today_outlined),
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
                icon: const Icon(Icons.close),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(
              key: const Key('history-category-all'),
              label: const Text('All'),
              selected: selectedCategory == null,
              onSelected: (_) => onCategoryChanged(null),
            ),
            for (final category in _mealCategories)
              ChoiceChip(
                key: Key('history-category-$category'),
                label: Text(_categoryLabel(category)),
                selected: selectedCategory == category,
                onSelected: (selected) {
                  onCategoryChanged(selected ? category : null);
                },
              ),
          ],
        ),
      ],
    );
  }
}

class _MealHistoryCard extends StatelessWidget {
  const _MealHistoryCard({required this.meal, required this.onTap});

  final MealRecord meal;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final foodNames = meal.foodNames.isEmpty
        ? 'No food items'
        : meal.foodNames.join(', ');
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        leading: CircleAvatar(
          backgroundColor: Theme.of(context).colorScheme.secondaryContainer,
          child: const Icon(Icons.restaurant_outlined),
        ),
        title: Text(_categoryLabel(meal.category)),
        subtitle: Text(
          '$foodNames\n${_formatDateTime(meal.createdAt)}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        isThreeLine: true,
        trailing: Text('${_formatNumber(meal.calories)} kcal'),
      ),
    );
  }
}

class _HistoryMessage extends StatelessWidget {
  const _HistoryMessage({required this.message, this.isError = false});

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

String _formatDateTime(DateTime? value) => value == null
    ? 'Saving…'
    : DateFormat('d MMM yyyy · h:mm a').format(value.toLocal());

String _formatNumber(double value) => value == value.roundToDouble()
    ? value.toInt().toString()
    : value.toStringAsFixed(1);
