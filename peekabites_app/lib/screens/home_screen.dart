import 'package:material_ui/material_ui.dart';

import '../data/auth_repository.dart';
import '../data/meal_record.dart';
import '../data/meal_repository.dart';
import '../data/usda_food_service.dart';
import '../data/user_repository.dart';
import '../theme/app_theme.dart';
import '../widgets/pb_widgets.dart';
import 'dashboard_screen.dart';
import 'food_recommendations_screen.dart';
import 'food_scan_screen.dart';
import 'meal_detail_screen.dart';
import 'meal_history_screen.dart';
import 'profile_screen.dart';
import 'restaurant_recommendations_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.authRepository,
    required this.user,
    this.mealRepository,
    this.userRepository,
    this.usdaFoodService,
  });

  final AuthRepository authRepository;
  final AuthUser user;
  final MealRepository? mealRepository;
  final UserRepository? userRepository;
  final UsdaFoodService? usdaFoodService;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _isLoading = false;
  int _selectedIndex = 0;
  late final MealRepository _mealRepository =
      widget.mealRepository ?? MealRepository();
  late final UserRepository _userRepository =
      widget.userRepository ?? UserRepository();
  late final UsdaFoodService _usdaFoodService =
      widget.usdaFoodService ?? UsdaFoodService();
  late final bool _ownsUsdaFoodService = widget.usdaFoodService == null;

  @override
  void dispose() {
    if (_ownsUsdaFoodService) _usdaFoodService.close();
    super.dispose();
  }

  void _openScan() {
    setState(() => _selectedIndex = 2);
  }

  Future<void> _openHistory() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => MealHistoryScreen(
          userId: widget.user.uid,
          mealRepository: _mealRepository,
          onScanMeal: () {
            Navigator.of(context).maybePop();
            if (mounted) setState(() => _selectedIndex = 2);
          },
        ),
      ),
    );
  }

  Future<void> _openMeal(MealRecord meal) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => MealDetailScreen(
          userId: widget.user.uid,
          meal: meal,
          mealRepository: _mealRepository,
        ),
      ),
    );
  }

  Future<void> _signOut() async {
    setState(() => _isLoading = true);
    try {
      await widget.authRepository.signOut();
    } on AuthFailure catch (failure) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failure.message)));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          DashboardScreen(
            userId: widget.user.uid,
            mealRepository: _mealRepository,
            userRepository: _userRepository,
            onScan: _openScan,
            onOpenHistory: _openHistory,
            onOpenMeal: _openMeal,
          ),
          FoodRecommendationsScreen(
            embedded: true,
            userId: widget.user.uid,
            mealRepository: _mealRepository,
            userRepository: _userRepository,
          ),
          FoodScanScreen(
            userId: widget.user.uid,
            mealRepository: _mealRepository,
            usdaFoodService: _usdaFoodService,
            embedded: true,
          ),
          const RestaurantRecommendationsScreen(embedded: true),
          ProfileOverviewScreen(
            userId: widget.user.uid,
            email: widget.user.email,
            userRepository: _userRepository,
            onSignOut: _isLoading ? null : _signOut,
          ),
        ],
      ),
      bottomNavigationBar: PbBottomNav(
        selectedIndex: _selectedIndex,
        onSelected: (index) => setState(() => _selectedIndex = index),
      ),
    );
  }
}
