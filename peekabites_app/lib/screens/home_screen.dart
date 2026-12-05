import 'package:material_ui/material_ui.dart';

import '../data/auth_repository.dart';
import '../data/meal_repository.dart';
import 'dashboard_screen.dart';
import 'food_scan_screen.dart';
import 'meal_history_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.authRepository,
    required this.user,
    this.mealRepository,
  });

  final AuthRepository authRepository;
  final AuthUser user;
  final MealRepository? mealRepository;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _isLoading = false;
  int _selectedIndex = 0;
  int _historyRefreshToken = 0;
  late final MealRepository _mealRepository =
      widget.mealRepository ?? MealRepository();

  String get _title => switch (_selectedIndex) {
    0 => 'PeekaBites',
    1 => 'Scan a meal',
    _ => 'Meal history',
  };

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
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_title),
        actions: [
          TextButton.icon(
            onPressed: _isLoading ? null : _signOut,
            icon: const Icon(Icons.logout),
            label: const Text('Log out'),
          ),
        ],
      ),
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          DashboardScreen(
            userId: widget.user.uid,
            mealRepository: _mealRepository,
          ),
          FoodScanScreen(
            userId: widget.user.uid,
            mealRepository: _mealRepository,
          ),
          MealHistoryScreen(
            userId: widget.user.uid,
            mealRepository: _mealRepository,
            refreshToken: _historyRefreshToken,
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() {
            _selectedIndex = index;
            if (index == 2) _historyRefreshToken++;
          });
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard),
            label: 'Dashboard',
          ),
          NavigationDestination(
            icon: Icon(Icons.camera_alt_outlined),
            selectedIcon: Icon(Icons.camera_alt),
            label: 'Scan meal',
          ),
          NavigationDestination(
            icon: Icon(Icons.history_outlined),
            selectedIcon: Icon(Icons.history),
            label: 'History',
          ),
        ],
      ),
    );
  }
}
