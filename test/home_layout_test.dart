import 'dart:async';
import 'dart:io';

import 'package:e_stand_assistant/main.dart';
import 'package:e_stand_assistant/models/territory.dart';
import 'package:e_stand_assistant/providers/hours_provider.dart';
import 'package:e_stand_assistant/providers/settings_provider.dart';
import 'package:e_stand_assistant/providers/stand_auth_provider.dart';
import 'package:e_stand_assistant/providers/stand_bookings_provider.dart';
import 'package:e_stand_assistant/providers/territories_provider.dart';
import 'package:e_stand_assistant/providers/territory_houses_provider.dart';
import 'package:e_stand_assistant/providers/territory_records_provider.dart';
import 'package:e_stand_assistant/providers/visit_records_provider.dart';
import 'package:e_stand_assistant/providers/visits_provider.dart';
import 'package:e_stand_assistant/screens/home/home_screen.dart';
import 'package:e_stand_assistant/screens/settings/backup_section.dart';
import 'package:e_stand_assistant/services/storage_service.dart';
import 'package:e_stand_assistant/widgets/ios_glass.dart';
import 'package:e_stand_assistant/widgets/quick_add_house_sheet.dart';
import 'package:e_stand_assistant/widgets/undo_snack_bar.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('home_layout_');
    await initializeDateFormatting('ru');
  });

  tearDown(() async => dir.delete(recursive: true));

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
    }
  }

  Future<void> pumpHome(WidgetTester tester, Size size) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    late StorageService storage;
    await tester.runAsync(() async {
      storage = StorageService(hiveDirectoryPathOverride: dir.path);
      await storage.init();
      await storage.addTerritory(Territory(id: 't', fieldNumber: '12'));
    });
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider.value(value: storage),
          ChangeNotifierProvider(create: (_) => HoursProvider(storage)),
          ChangeNotifierProvider(create: (_) => VisitsProvider(storage)),
          ChangeNotifierProvider(create: (_) => SettingsProvider(storage)),
          ChangeNotifierProvider(create: (_) => TerritoriesProvider(storage)),
          ChangeNotifierProvider(
            create: (_) => TerritoryHousesProvider(storage),
          ),
          ChangeNotifierProvider(
            create: (_) => TerritoryRecordsProvider(storage),
          ),
          ChangeNotifierProvider(create: (_) => VisitRecordsProvider(storage)),
          ChangeNotifierProvider(create: (_) => StandBookingsProvider()),
          ChangeNotifierProvider(
            create: (c) => StandAuthProvider(
              c.read<SettingsProvider>(),
              c.read<StandBookingsProvider>(),
            ),
          ),
        ],
        child: MaterialApp(
          theme: buildAppTheme(Brightness.light),
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          supportedLocales: const [Locale('ru')],
          locale: const Locale('ru'),
          home: const HomeScreen(),
        ),
      ),
    );
    await settle(tester);
  }

  // Закрытие Hive ждёт записи из поддельной зоны теста, поэтому здесь.
  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    var closed = false;
    unawaited(Hive.close().then((_) => closed = true));
    for (var i = 0; i < 40 && !closed; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
    }
    expect(closed, isTrue);
  }

  testWidgets('от 600 панель слева, вкладка и набранное остаются', (
    tester,
  ) async {
    // Строка состояния не должна добавлять высоту нижней панели.
    tester.view.padding = const FakeViewPadding(top: 24);
    addTearDown(tester.view.resetPadding);
    await pumpHome(tester, const Size(400, 800));
    expect(find.byType(NavigationRail), findsNothing);
    expect(tester.getSize(find.byType(NavigationBar)).height, 56);
    await tester.tap(find.text('Участки'));
    await settle(tester);
    await tester.enterText(find.byType(TextField), '12');

    tester.view.physicalSize = const Size(700, 360);
    await settle(tester);
    expect(tester.takeException(), isNull);
    expect(find.byType(NavigationBar), findsNothing);
    final rail = tester.widget<NavigationRail>(find.byType(NavigationRail));
    expect(rail.selectedIndex, 3);
    expect(rail.destinations, hasLength(5));
    expect(find.widgetWithText(TextField, '12'), findsOneWidget);

    HomeScreen.changeTab(4);
    await settle(tester);
    expect(find.text('Приложение'), findsOneWidget);
    await close(tester);
  });

  testWidgets('быстрое добавление не заводит двойников', (tester) async {
    await pumpHome(tester, const Size(400, 900));
    Future<void> add(String territory, String label) async {
      QuickAddHouseSheet.show(tester.element(find.byType(ListView).first));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), territory);
      await tester.enterText(fields.at(1), label);
      // Плитки геометки и фото одной высоты.
      expect(
        tester
            .getSize(
              find
                  .ancestor(
                    of: find.text('Текущая геолокация'),
                    matching: find.byType(InkWell),
                  )
                  .first,
            )
            .height,
        tester
            .getSize(
              find
                  .ancestor(
                    of: find.text('Добавить фото'),
                    matching: find.byType(InkWell),
                  )
                  .first,
            )
            .height,
      );
      await tester.tap(find.text('Сохранить'));
      await settle(tester);
    }

    await add(' 12 ', '7');
    final storage = tester
        .element(find.byType(HomeScreen))
        .read<StorageService>();
    expect(storage.getAllTerritories(), hasLength(1));
    expect(storage.getAllTerritoryHouses(), hasLength(1));

    await add('12', '7');
    expect(find.text('Дом 7 уже есть'), findsOneWidget);
    expect(storage.getAllTerritoryHouses(), hasLength(1));
    await close(tester);
  });

  testWidgets('iOS: конец длинного списка прокручивается выше панели', (
    tester,
  ) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform_views,
      (call) async {
        // Панель шлёт вкладку и цвета в канал своего нативного вида.
        if (call.method == 'create') {
          tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            MethodChannel(
              'timeserve/glass_tab_bar/${(call.arguments as Map)['id']}',
            ),
            (_) async => null,
          );
        }
        return null;
      },
    );
    tester.view.padding = const FakeViewPadding(bottom: 34);
    tester.view.viewPadding = const FakeViewPadding(bottom: 34);
    await pumpHome(tester, const Size(400, 700));
    // Капсула начинается под прозрачным запасом.
    final capsule =
        tester.getRect(find.byType(GlassTabBar)).top + glassTabBarHeadroom;
    expect(capsule, 700 - 66 - 34);
    expect(
      tester.getRect(find.byType(FloatingActionButton)).bottom,
      lessThanOrEqualTo(capsule),
    );
    final context = tester.element(find.byType(ListView).first);
    expect(Theme.of(context).textTheme.bodyLarge!.letterSpacing, 0);
    showUndoSnackBar(ScaffoldMessenger.of(context), 'Запись удалена', () {});
    await tester.pumpAndSettle();
    final snack = tester.getRect(
      find
          .descendant(
            of: find.byType(SnackBar),
            matching: find.byType(Material),
          )
          .first,
    );
    expect(snack.bottom, lessThanOrEqualTo(capsule));
    expect(
      snack.overlaps(tester.getRect(find.byType(FloatingActionButton))),
      isFalse,
    );
    await tester.pump(const Duration(seconds: 6));

    HomeScreen.changeTab(4);
    await settle(tester);
    final list = find.byType(SingleChildScrollView).first;
    await tester.drag(list, const Offset(0, -3000));
    await tester.pumpAndSettle();
    expect(
      tester.getRect(find.byType(BackupSection)).bottom,
      lessThanOrEqualTo(capsule),
    );
    await close(tester);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  for (final size in [const Size(400, 800), const Size(900, 600)]) {
    testWidgets('сообщение с «Отменить» не закрывает кнопку, $size', (
      tester,
    ) async {
      await pumpHome(tester, size);
      showUndoSnackBar(
        ScaffoldMessenger.of(tester.element(find.byType(ListView).first)),
        'Запись удалена',
        () {},
      );
      await tester.pumpAndSettle();
      final fab = tester.getRect(find.byType(FloatingActionButton));
      final bar = tester.getRect(
        find
            .descendant(
              of: find.byType(SnackBar),
              matching: find.byType(Material),
            )
            .first,
      );
      expect(bar.overlaps(fab), isFalse, reason: '$bar / $fab');
      await tester.pump(const Duration(seconds: 6));
      await close(tester);
    });
  }
}
