import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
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

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final wide = media.size.width >= 600;
    // Под клавиатурой нижних панелей не видно: без них экран поджимается ровно
    // по ней.
    final keyboard = media.viewInsets.bottom > 0;
    final screen = _screens[_currentIndex];
    // Здесь, а не внутри: removePadding ниже убирает отступ системы.
    final underBar = !wide && !keyboard
        ? glassTabBarHeight(context) - glassTabBarHeadroom
        : null;
    // Не Scaffold: сообщения внизу показывал бы он, поверх кнопки экрана.
    final layout = Column(
      children: [
        Expanded(
          child: Row(
            children: [
              if (wide)
                AppNavigationRail(
                  currentIndex: _currentIndex,
                  onSelected: changeTab,
                ),
              // Ключ сохраняет состояние вкладки при переходе через 600.
              Expanded(
                key: const ValueKey('screen'),
                child: MediaQuery.removePadding(
                  context: context,
                  removeLeft: wide,
                  removeBottom: !wide,
                  child: isIos ? _overGlassBar(screen, underBar) : screen,
                ),
              ),
            ],
          ),
        ),
        Visibility(
          visible: !keyboard,
          maintainState: true,
          child: MediaQuery.removePadding(
            context: context,
            removeTop: true,
            removeBottom: !wide,
            child: const UpdateBar(),
          ),
        ),
        if (!isIos && !wide && !keyboard)
          // Без Scaffold отступ под строку состояния достался бы и панели.
          MediaQuery(
            data: media.copyWith(padding: media.padding.copyWith(top: 0)),
            child: AppNavigationBar(
              currentIndex: _currentIndex,
              onSelected: changeTab,
            ),
          ),
      ],
    );
    if (!isIos) return layout;
    // Стеклянная панель лежит поверх экрана: содержимое прокручивается под ней.
    return Stack(
      fit: StackFit.expand,
      children: [
        layout,
        if (!wide && !keyboard)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: AppNavigationBar(
              currentIndex: _currentIndex,
              onSelected: changeTab,
            ),
          ),
      ],
    );
  }

  /// Нижний отступ экрана под панелью. viewPadding тоже: по нему вложенный
  /// Scaffold ставит плавающую кнопку. Обёртка есть и без панели, чтобы
  /// вкладка не теряла состояние при смене ширины и клавиатуре.
  Widget _overGlassBar(Widget screen, double? bottom) => Builder(
    builder: (context) {
      var media = MediaQuery.of(context);
      if (bottom != null) {
        media = media.copyWith(
          padding: media.padding.copyWith(bottom: bottom),
          viewPadding: media.viewPadding.copyWith(bottom: bottom),
        );
      }
      return MediaQuery(data: media, child: screen);
    },
  );
}

const _tabs = [
  ('Статистика', Icons.bar_chart_outlined, Icons.bar_chart),
  ('Посещения', Icons.group_outlined, Icons.group),
  ('Главное', Icons.schedule_outlined, Icons.schedule),
  ('Участки', Icons.map_outlined, Icons.map),
  ('Настройки', Icons.settings_outlined, Icons.settings),
];

/// Те же пять разделов слева, для ширины от 600.
class AppNavigationRail extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onSelected;

  const AppNavigationRail({
    super.key,
    required this.currentIndex,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return NavigationRail(
      selectedIndex: currentIndex,
      onDestinationSelected: onSelected,
      labelType: NavigationRailLabelType.all,
      minWidth: 96,
      // На низком экране пять разделов прокручиваются.
      scrollable: true,
      destinations: [
        for (final (label, icon, selectedIcon) in _tabs)
          NavigationRailDestination(
            icon: Icon(icon),
            selectedIcon: Icon(selectedIcon),
            label: Text(label),
          ),
      ],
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

  /// Крупный шрифт растёт до 1.3, но не дальше, чем самая длинная подпись
  /// помещается в свою пятую часть панели: иначе слово рвётся посередине.
  double _maxLabelScale(BuildContext context, TextStyle style) {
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
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    // Без разрядки все пять подписей входят в 320 px.
    final style = theme.textTheme.labelMedium!.copyWith(letterSpacing: 0);
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: _maxLabelScale(context, style),
      child: NavigationBar(
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => style.copyWith(
            color: states.contains(WidgetState.selected)
                ? colors.onSurface
                : colors.onSurfaceVariant,
          ),
        ),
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
