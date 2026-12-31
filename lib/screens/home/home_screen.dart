import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/hours_provider.dart';
import '../../providers/visits_provider.dart';
import '../../utils/widget_launcher.dart';
import '../../widgets/quick_add_hours_sheet.dart';
import '../../widgets/ios_glass.dart';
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

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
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
    WidgetsBinding.instance.addObserver(this);
    WidgetLauncher.pendingAction.addListener(_handlePendingWidgetAction);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _handlePendingWidgetAction();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    WidgetLauncher.pendingAction.removeListener(_handlePendingWidgetAction);
    if (HomeScreen._instance == this) {
      HomeScreen._instance = null;
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    // За ночь в фоне наступил новый день.
    final hours = context.read<HoursProvider>();
    if (hours.refreshToday()) {
      context.read<VisitsProvider>().setSelectedMonth(hours.selectedMonth);
    }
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
          Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const AddTerritoryScreen()));
          break;
        case 'quick_add_visit':
          Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const AddVisitScreen()));
          break;
      }
    });
  }

  /// extendBody поднимает только padding, а плавающую кнопку вложенный
  /// Scaffold ставит по viewPadding: без этого она прячется за панелью.
  Widget _aboveTabBar(Widget screen) => Builder(
    builder: (context) {
      final media = MediaQuery.of(context);
      return MediaQuery(
        data: media.copyWith(
          viewPadding: media.viewPadding.copyWith(bottom: media.padding.bottom),
        ),
        child: screen,
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Содержимое прокручивается под стеклянной панелью.
      extendBody: isIos,
      body: isIos
          ? _aboveTabBar(_screens[_currentIndex])
          : _screens[_currentIndex],
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const UpdateBar(),
          AppNavigationBar(currentIndex: _currentIndex, onSelected: changeTab),
        ],
      ),
    );
  }
}

class AppNavigationBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onSelected;

  const AppNavigationBar({
    super.key,
    required this.currentIndex,
    required this.onSelected,
  });

  static const _tabs = [
    ('Статистика', Icons.bar_chart_outlined, Icons.bar_chart),
    ('Посещения', Icons.group_outlined, Icons.group),
    ('Главное', Icons.schedule_outlined, Icons.schedule),
    ('Участки', Icons.map_outlined, Icons.map),
    ('Настройки', Icons.settings_outlined, Icons.settings),
  ];

  /// Крупный шрифт растёт до 1.3, но не дальше, чем самая длинная подпись
  /// помещается в свою пятую часть панели: иначе слово рвётся посередине.
  double _maxLabelScale(BuildContext context) {
    final style = DefaultTextStyle.of(context).style.merge(
      Theme.of(context).navigationBarTheme.labelTextStyle?.resolve({}),
    );
    var widest = 1.0;
    for (final (label, _, _) in _tabs) {
      final painter = TextPainter(
        text: TextSpan(text: label, style: style),
        textDirection: TextDirection.ltr,
      )..layout();
      widest = math.max(widest, painter.width);
      painter.dispose();
    }
    final padding = MediaQuery.paddingOf(context);
    final slot =
        (MediaQuery.sizeOf(context).width - padding.horizontal) / _tabs.length;
    // Запас в пиксель на округление.
    return math.min(1.3, (slot - 1) / widest);
  }

  @override
  Widget build(BuildContext context) {
    if (isIos) {
      return GlassTabBar(currentIndex: currentIndex, onSelected: onSelected);
    }
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: _maxLabelScale(context),
      child: NavigationBar(
        selectedIndex: currentIndex,
        onDestinationSelected: onSelected,
        destinations: [
          for (final (label, icon, selectedIcon) in _tabs)
            NavigationDestination(
              icon: Icon(icon),
              selectedIcon: Icon(selectedIcon),
              label: label,
            ),
        ],
      ),
    );
  }
}
