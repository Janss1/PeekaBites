import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../data/meal_record.dart';
import '../data/meal_repository.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({
    super.key,
    required this.userId,
    required this.mealRepository,
    this.onOpenFoodRecommendations,
    this.onOpenRestaurants,
  });

  final String userId;
  final MealRepository mealRepository;
  final VoidCallback? onOpenFoodRecommendations;
  final VoidCallback? onOpenRestaurants;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<MealRecord>>(
      stream: mealRepository.watchToday(userId),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _DashboardMessage(
            message: 'Unable to load today’s meals: ${snapshot.error}',
            isError: true,
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final meals = snapshot.data ?? const <MealRecord>[];
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'Today’s nutrition',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 4),
            Text(
              DateFormat('EEEE, d MMMM').format(DateTime.now()),
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            _TodaySummary(meals: meals),
            const SizedBox(height: 24),
            Text('Recent meals', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            _RecentMeals(userId: userId, mealRepository: mealRepository),
            const SizedBox(height: 24),
            if (onOpenFoodRecommendations != null ||
                onOpenRestaurants != null) ...[
              Text('Ideas', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              if (onOpenFoodRecommendations != null)
                Card(
                  child: ListTile(
                    key: const Key('open-food-recommendations'),
                    onTap: onOpenFoodRecommendations,
                    leading: const Icon(Icons.lightbulb_outline),
                    title: const Text('Recommended foods'),
                    subtitle: const Text(
                      'Food ideas that match your preferences and allergens.',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                  ),
                ),
              if (onOpenRestaurants != null)
                Card(
                  child: ListTile(
                    key: const Key('open-restaurants'),
                    onTap: onOpenRestaurants,
                    leading: const Icon(Icons.place_outlined),
                    title: const Text('Nearby restaurants'),
                    subtitle: const Text(
                      'Find places to eat around your current location.',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                  ),
                ),
              const SizedBox(height: 16),
            ],
            Text(
              'These are totals from meals you recorded, not goals.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        );
      },
    );
  }
}

class _TodaySummary extends StatelessWidget {
  const _TodaySummary({required this.meals});

  final List<MealRecord> meals;

  @override
  Widget build(BuildContext context) {
    final calories = meals.fold<double>(
      0,
      (total, meal) => total + meal.calories,
    );
    final protein = meals.fold<double>(
      0,
      (total, meal) => total + meal.protein,
    );
    final carbohydrates = meals.fold<double>(
      0,
      (total, meal) => total + meal.carbohydrates,
    );
    final fat = meals.fold<double>(0, (total, meal) => total + meal.fat);

    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.primary,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Recorded calories',
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(color: Theme.of(context).colorScheme.onPrimary),
              ),
              const SizedBox(height: 8),
              Text(
                '${_format(calories)} kcal',
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onPrimary,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${meals.length} ${meals.length == 1 ? 'meal' : 'meals'} saved today',
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: Theme.of(context).colorScheme.onPrimary),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _MacroCard(label: 'Protein', value: protein),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _MacroCard(label: 'Carbs', value: carbohydrates),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _MacroCard(label: 'Fat', value: fat),
            ),
          ],
        ),
      ],
    );
  }
}

class _MacroCard extends StatelessWidget {
  const _MacroCard({required this.label, required this.value});

  final String label;
  final double value;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      child: Column(
        children: [
          Text(label, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 5),
          Text(
            '${_format(value)} g',
            style: Theme.of(context).textTheme.titleMedium,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    ),
  );
}

class _RecentMeals extends StatelessWidget {
  const _RecentMeals({required this.userId, required this.mealRepository});

  final String userId;
  final MealRepository mealRepository;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<MealRecord>>(
      stream: mealRepository.watchRecent(userId),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _DashboardMessage(
            message: 'Unable to load recent meals: ${snapshot.error}',
            isError: true,
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.all(18),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final meals = snapshot.data ?? const <MealRecord>[];
        if (meals.isEmpty) {
          return const _DashboardMessage(
            message:
                'No meals recorded yet. Scan or add a meal to get started.',
          );
        }
        return Column(
          children: meals
              .map(
                (meal) => Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: Theme.of(context)
                          .colorScheme
                          .secondaryContainer,
                      child: const Icon(Icons.restaurant_outlined),
                    ),
                    title: Text(_capitalize(meal.category)),
                    subtitle: Text(
                      '${meal.foodNames.join(', ')}\n'
                      '${meal.createdAt == null ? 'Saving…' : DateFormat('d MMM · h:mm a').format(meal.createdAt!)}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    isThreeLine: true,
                    trailing: Text('${_format(meal.calories)} kcal'),
                  ),
                ),
              )
              .toList(growable: false),
        );
      },
    );
  }
}

class _DashboardMessage extends StatelessWidget {
  const _DashboardMessage({required this.message, this.isError = false});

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

String _capitalize(String value) =>
    value.isEmpty ? value : '${value[0].toUpperCase()}${value.substring(1)}';

String _format(double value) => value == value.roundToDouble()
    ? value.toInt().toString()
    : value.toStringAsFixed(1);
