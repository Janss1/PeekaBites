import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../data/meal_record.dart';
import '../data/meal_repository.dart';
import 'meal_detail_screen.dart';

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
  bool _hasMore = false;
  bool _isInitialLoading = true;
  bool _isLoadingMore = false;
  String? _error;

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

  @override
  Widget build(BuildContext context) {
    if (_isInitialLoading) {
      return const Center(child: CircularProgressIndicator());
    }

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
          if (_error != null) ...[
            _HistoryMessage(message: _error!, isError: true),
            const SizedBox(height: 12),
          ],
          if (_meals.isEmpty)
            _error == null
                ? const _HistoryMessage(
                    message:
                        'No meals yet. Save a meal from the Scan tab to see it '
                        'here.',
                  )
                : const SizedBox.shrink()
          else
            ..._meals.map(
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
