import 'dart:io';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../data/meal_photo_store.dart';
import '../data/meal_record.dart';
import '../data/meal_repository.dart';
import '../data/user_profile.dart';
import '../data/user_repository.dart';
import '../theme/app_theme.dart';
import '../widgets/pb_widgets.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({
    super.key,
    required this.userId,
    required this.mealRepository,
    required this.userRepository,
    this.onScan,
    this.onOpenHistory,
    this.onOpenMeal,
  });

  final String userId;
  final MealRepository mealRepository;
  final UserRepository userRepository;
  final VoidCallback? onScan;
  final VoidCallback? onOpenHistory;
  final ValueChanged<MealRecord>? onOpenMeal;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: StreamBuilder<List<MealRecord>>(
        stream: mealRepository.watchToday(userId),
        builder: (context, todaySnapshot) {
          final todayMeals = todaySnapshot.data ?? const <MealRecord>[];
          return PbScrollBody(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
            children: [
              _Greeting(userId: userId, userRepository: userRepository),
              const SizedBox(height: 18),
              _ScanHero(onScan: onScan),
              const SizedBox(height: 24),
              _TodaySection(meals: todayMeals),
              const SizedBox(height: 24),
              _RecentSection(
                userId: userId,
                mealRepository: mealRepository,
                onScan: onScan,
                onOpenHistory: onOpenHistory,
                onOpenMeal: onOpenMeal,
              ),
              const SizedBox(height: 22),
              Text(
                'These are totals from meals you recorded, not goals.',
                textAlign: TextAlign.center,
                style: AppText.small,
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Greeting extends StatelessWidget {
  const _Greeting({required this.userId, required this.userRepository});

  final String userId;
  final UserRepository userRepository;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<UserProfile?>(
      stream: userRepository.watchProfile(userId),
      builder: (context, snapshot) {
        final name = _displayName(snapshot.data);
        final hour = DateTime.now().hour;
        final greeting = hour < 12
            ? 'Good morning'
            : hour < 17
            ? 'Good afternoon'
            : 'Good evening';
        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(greeting, style: AppText.muted),
                  const SizedBox(height: 2),
                  Text(
                    name == 'there' ? 'Hi there' : 'Hi, $name',
                    style: AppText.pageTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            const PbGhostMark(size: 40),
          ],
        );
      },
    );
  }

  String _displayName(UserProfile? profile) {
    final name = profile?.displayName.trim() ?? '';
    if (name.isNotEmpty) return name;
    final email = profile?.email ?? '';
    if (email.contains('@')) return email.split('@').first;
    return 'there';
  }
}

class _ScanHero extends StatelessWidget {
  const _ScanHero({this.onScan});

  final VoidCallback? onScan;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('What are you eating?', style: AppText.heroTitle),
          const SizedBox(height: 6),
          const Text(
            "Snap a photo and we'll find the food for you.",
            style: AppText.heroBody,
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: 168,
            height: 46,
            child: FilledButton.icon(
              onPressed: onScan,
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: AppColors.primary,
                minimumSize: const Size(0, 46),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                textStyle: AppText.button,
              ),
              icon: const Icon(Icons.photo_camera_outlined, size: 18),
              label: const Text('Scan a meal'),
            ),
          ),
        ],
      ),
    );
  }
}

class _TodaySection extends StatelessWidget {
  const _TodaySection({required this.meals});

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
    final count = meals.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(child: Text('Today', style: AppText.sectionTitle)),
            Text(
              '$count ${count == 1 ? 'meal' : 'meals'} saved',
              style: AppText.small,
            ),
          ],
        ),
        const SizedBox(height: 12),
        PbMetricRow(
          calories: calories,
          protein: protein,
          carbohydrates: carbohydrates,
          fat: fat,
        ),
        const SizedBox(height: 18),
        const PbDivider(),
      ],
    );
  }
}

class _RecentSection extends StatelessWidget {
  const _RecentSection({
    required this.userId,
    required this.mealRepository,
    this.onScan,
    this.onOpenHistory,
    this.onOpenMeal,
  });

  final String userId;
  final MealRepository mealRepository;
  final VoidCallback? onScan;
  final VoidCallback? onOpenHistory;
  final ValueChanged<MealRecord>? onOpenMeal;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<MealRecord>>(
      stream: mealRepository.watchRecent(userId),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return PbMessageCard(
            message: 'Unable to load recent meals: ${snapshot.error}',
            isError: true,
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 28),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final meals = snapshot.data ?? const <MealRecord>[];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text('Recent meals', style: AppText.sectionTitle),
                ),
                if (onOpenHistory != null)
                  TextButton(
                    onPressed: onOpenHistory,
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.primary,
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                    ),
                    child: const Text(
                      'See history',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            if (meals.isEmpty)
              PbEmptyState(
                compact: true,
                icon: Icons.restaurant_outlined,
                title: 'No meals yet',
                message: 'Scan your first meal to see it here.',
                action: SizedBox(
                  width: 180,
                  child: PbPrimaryButton(
                    label: 'Scan a meal',
                    icon: Icons.photo_camera_outlined,
                    onPressed: onScan,
                  ),
                ),
              )
            else
              for (var index = 0; index < meals.length; index++) ...[
                PbMealRow(
                  title: _mealTitle(meals[index]),
                  subtitle:
                      '${capitalizeFirst(meals[index].category)} · '
                      '${_mealTime(meals[index])}',
                  trailingText: '${formatNumber(meals[index].calories)} kcal',
                  leadingIcon: _mealIcon(meals[index].category),
                  leadingPhoto: _photoFor(meals[index]),
                  onTap: onOpenMeal == null
                      ? null
                      : () => onOpenMeal!(meals[index]),
                ),
                if (index != meals.length - 1) const PbDivider(),
              ],
          ],
        );
      },
    );
  }

  Future<File?>? _photoFor(MealRecord meal) {
    final mealId = meal.mealId;
    if (mealId == null) return null;
    return MealPhotoStore.instance.photo(uid: userId, mealId: mealId);
  }

  String _mealTitle(MealRecord meal) => meal.foodNames.isEmpty
      ? capitalizeFirst(meal.category)
      : meal.foodNames.join(', ');

  String _mealTime(MealRecord meal) {
    final createdAt = meal.createdAt;
    if (createdAt == null) return 'Saving…';
    return DateFormat('h:mm a').format(createdAt.toLocal());
  }

  IconData _mealIcon(String category) => switch (category) {
    'breakfast' => Icons.free_breakfast_outlined,
    'lunch' => Icons.lunch_dining_outlined,
    'dinner' => Icons.dinner_dining_outlined,
    'snack' => Icons.bakery_dining_outlined,
    _ => Icons.restaurant_outlined,
  };
}
