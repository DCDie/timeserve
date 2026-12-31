import 'package:flutter/material.dart';

import '../../utils/status_colors.dart';
import '../../utils/widget_launcher.dart';
import '../../widgets/quick_add_hours_sheet.dart';
import '../../widgets/quick_add_house_sheet.dart';
import '../../widgets/update_bar.dart';
import '../statistics/statistics_screen.dart';
import '../hours/hours_screen.dart';
import '../settings/settings_screen.dart';
import '../territories/add_territory_screen.dart';
import '../territories/territories_screen.dart';
import '../visits/add_visit_screen.dart';
import '../visits/visits_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
  
  static _HomeScreenState? _instance;
  
  static void changeTab(int index) {
    _instance?.changeTab(index);
  }
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 2; // Start on Hours screen

  final List<Widget> _screens = [
    const StatisticsScreen(),
    const VisitsScreen(),
    const HoursScreen(),
    const TerritoriesScreen(),
    const SettingsScreen(),
  ];
  
  void changeTab(int index) {
    if (mounted) {
      setState(() {
        _currentIndex = index;
      });
    }
  }

  @override
  void initState() {
    super.initState();
    HomeScreen._instance = this;
    WidgetLauncher.pendingAction.addListener(_handlePendingWidgetAction);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _handlePendingWidgetAction();
    });
  }

  @override
  void dispose() {
    WidgetLauncher.pendingAction.removeListener(_handlePendingWidgetAction);
    if (HomeScreen._instance == this) {
      HomeScreen._instance = null;
    }
    super.dispose();
  }

  void _handlePendingWidgetAction() {
    if (!mounted) return;
    final action = WidgetLauncher.pendingAction.value;
    if (action == null) return;
    WidgetLauncher.consume();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      switch (action) {
        case 'quick_add':
          QuickAddHouseSheet.show(context);
          break;
        case 'quick_add_hours':
          QuickAddHoursSheet.show(context);
          break;
        case 'quick_add_territory':
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => const AddTerritoryScreen(),
            ),
          );
          break;
        case 'quick_add_visit':
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => const AddVisitScreen(),
            ),
          );
          break;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _screens[_currentIndex],
      // shortcut: подписи вкладок растут только до 1.0, иначе пять не влезают;
      // убрать, если вкладок станет меньше.
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const UpdateBar(),
          MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.0,
            child: BottomNavigationBar(
              currentIndex: _currentIndex,
              onTap: (index) {
                setState(() {
                  _currentIndex = index;
                });
              },
              type: BottomNavigationBarType.fixed,
              selectedItemColor: Theme.of(context).colorScheme.primary,
              unselectedItemColor: Theme.of(context).colorScheme.mutedText,
              // Все пять подписей целиком на ширине 375.
              selectedLabelStyle: const TextStyle(fontSize: 11, letterSpacing: 0),
              unselectedLabelStyle: const TextStyle(fontSize: 11, letterSpacing: 0),
              items: const [
                BottomNavigationBarItem(
                  icon: Icon(Icons.bar_chart_outlined),
                  activeIcon: Icon(Icons.bar_chart),
                  label: 'Статистика',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.person_outline),
                  activeIcon: Icon(Icons.person),
                  label: 'Посещения',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.access_time_outlined),
                  activeIcon: Icon(Icons.access_time),
                  label: 'Главное',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.public_outlined),
                  activeIcon: Icon(Icons.public),
                  label: 'Участки',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.settings_outlined),
                  activeIcon: Icon(Icons.settings),
                  label: 'Настройки',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

