import 'dart:async';
import 'dart:io';

import 'package:e_stand_assistant/models/territory.dart';
import 'package:e_stand_assistant/models/territory_house.dart';
import 'package:e_stand_assistant/models/territory_record.dart';
import 'package:e_stand_assistant/models/visit.dart';
import 'package:e_stand_assistant/providers/territories_provider.dart';
import 'package:e_stand_assistant/providers/territory_houses_provider.dart';
import 'package:e_stand_assistant/providers/territory_records_provider.dart';
import 'package:e_stand_assistant/providers/visit_records_provider.dart';
import 'package:e_stand_assistant/providers/visits_provider.dart';
import 'package:e_stand_assistant/screens/territories/edit_territory_house_screen.dart';
import 'package:e_stand_assistant/screens/territories/edit_territory_screen.dart';
import 'package:e_stand_assistant/screens/territories/house_detail_screen.dart';
import 'package:e_stand_assistant/screens/territories/territories_screen.dart';
import 'package:e_stand_assistant/screens/territories/territory_detail_screen.dart';
import 'package:e_stand_assistant/screens/visits/visit_detail_screen.dart';
import 'package:e_stand_assistant/services/storage_service.dart';
import 'package:e_stand_assistant/widgets/custom_app_bar.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

void main() {
  late Directory dir;
  late StorageService storage;

  // Каждый раз новый: объект Hive нельзя положить в следующую базу.
  Territory territory() =>
      Territory(id: 't', fieldNumber: '12', postalCode: '2001');
  TerritoryHouse house() => TerritoryHouse(
    id: '100',
    territoryId: 't',
    unitType: HouseUnitType.house,
    label: '14',
  );
  TerritoryHouse flat(int n) => TerritoryHouse(
    id: '${100 + n}',
    territoryId: 't',
    unitType: HouseUnitType.apartment,
    label: '$n',
    parentHouseId: '100',
  );

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('territory_ui_');
    await initializeDateFormatting('ru');
    // Карта в форме дома спрашивает папку кэша.
    TestWidgetsFlutterBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => dir.path,
        );
  });

  tearDown(() async => dir.delete(recursive: true));

  // Hive — настоящий IO: после действия, которое пишет, нужен runAsync.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
    }
  }

  // Запись по нажатию начата в поддельной зоне теста, и закрытие Hive ждёт
  // её там же: в tearDown оно повисло бы, поэтому прокачиваем здесь.
  void uiTest(String name, Future<void> Function(WidgetTester) body) {
    testWidgets(name, (tester) async {
      await body(tester);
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
    });
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await settle(tester);
  }

  Future<void> pumpApp(
    WidgetTester tester,
    Widget screen, {
    int flats = 0,
    Future<void> Function()? seed,
  }) async {
    await tester.runAsync(() async {
      storage = StorageService(hiveDirectoryPathOverride: dir.path);
      await storage.init();
      await storage.addTerritory(territory());
      await storage.addTerritoryHouse(house());
      await storage.addTerritoryHousesBatch([
        for (var i = 1; i <= flats; i++) flat(i),
      ]);
      await seed?.call();
    });
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider.value(value: storage),
          ChangeNotifierProvider(create: (_) => TerritoriesProvider(storage)),
          ChangeNotifierProvider(
            create: (_) => TerritoryHousesProvider(storage),
          ),
          ChangeNotifierProvider(
            create: (_) => TerritoryRecordsProvider(storage),
          ),
          ChangeNotifierProvider(create: (_) => VisitsProvider(storage)),
          ChangeNotifierProvider(create: (_) => VisitRecordsProvider(storage)),
        ],
        child: MaterialApp(home: screen),
      ),
    );
    await settle(tester);
  }

  HouseDetailScreen houseScreen() =>
      HouseDetailScreen(house: house(), territoryFieldNumber: '12');

  List<String> labels() =>
      [for (final a in storage.getApartmentsForHouse('100')) a.label]
        ..sort(compareHouseLabels);

  uiTest('one apartment can be added to an empty house', (tester) async {
    await pumpApp(tester, houseScreen());
    await tap(tester, find.text('Добавить квартиры'));
    await tester.enterText(find.byType(TextField).last, '5');
    await tap(tester, find.text('Сохранить'));
    expect(labels(), ['5']);
    expect(find.bySemanticsLabel('Квартира 5: без отметки'), findsOneWidget);
  });

  uiTest('skipped numbers are named before saving, duplicates refused', (
    tester,
  ) async {
    await pumpApp(tester, houseScreen(), flats: 3);
    await tap(tester, find.text('Добавить квартиры'));

    await tester.enterText(find.byType(TextField).last, '2');
    await tester.pumpAndSettle();
    expect(find.text('Квартира 2 уже есть'), findsOneWidget);
    await tap(tester, find.text('Сохранить'));
    expect(labels(), ['1', '2', '3']);

    await tap(tester, find.text('Несколько'));
    await tester.enterText(find.widgetWithText(TextField, 'От'), '2');
    await tester.enterText(find.widgetWithText(TextField, 'До'), '5');
    await tester.pumpAndSettle();
    expect(find.text('Квартиры 2–3 уже есть, добавим 4–5'), findsOneWidget);
    await tap(tester, find.text('Сохранить'));
    expect(labels(), ['1', '2', '3', '4', '5']);
  });

  uiTest('marks save at once; the note survives neighbours', (tester) async {
    await pumpApp(tester, houseScreen(), flats: 3);
    await tap(tester, find.bySemanticsLabel('Квартира 1: без отметки'));
    await tap(tester, find.text('Ярый отказ').last);
    expect(storage.getApartmentsForHouse('100').first.isHardRefusal, isTrue);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Примечание'),
      'вход со двора',
    );
    await tap(tester, find.text('2 ›'));
    expect(find.text('Квартира 2'), findsOneWidget);
    expect(find.text('вход со двора'), findsNothing);
    await tap(tester, find.text('‹ 1'));
    expect(find.text('вход со двора'), findsOneWidget);
    expect(storage.getApartmentsForHouse('100').first.notes, 'вход со двора');
  });

  uiTest('not home is set and cleared by the same button', (tester) async {
    await pumpApp(tester, houseScreen(), flats: 1);
    await tap(tester, find.bySemanticsLabel('Квартира 1: без отметки'));
    await tap(tester, find.byType(FilterChip).last);
    expect(storage.getApartmentsForHouse('100').single.notHomeAt, isNotNull);
    await tap(tester, find.byType(FilterChip).last);
    expect(storage.getApartmentsForHouse('100').single.notHomeAt, isNull);
  });

  uiTest('every linked visit is reachable from the apartment', (tester) async {
    await pumpApp(
      tester,
      houseScreen(),
      flats: 1,
      seed: () async {
        for (final (id, name) in [('v1', 'Анна'), ('v2', 'Борис')]) {
          await storage.addVisit(
            Visit(
              id: id,
              date: DateTime(2026, 3, id == 'v1' ? 2 : 1),
              personName: name,
              houseId: '101',
            ),
          );
        }
      },
    );
    await tap(tester, find.bySemanticsLabel('Квартира 1: первый разговор'));
    expect(find.text('Анна'), findsOneWidget);
    await tap(tester, find.text('Борис'));
    expect(find.byType(VisitDetailScreen), findsOneWidget);
  });

  uiTest('a house with apartments cannot become an apartment', (tester) async {
    await pumpApp(
      tester,
      EditTerritoryHouseScreen(
        territoryId: 't',
        territoryFieldNumber: '12',
        house: house(),
      ),
      flats: 1,
    );
    expect(find.textContaining('тип поменять нельзя'), findsOneWidget);
    expect(
      tester
          .widget<DropdownButton<HouseUnitType>>(
            find.byType(DropdownButton<HouseUnitType>),
          )
          .onChanged,
      isNull,
    );
  });

  uiTest('a taken territory number blocks saving', (tester) async {
    await pumpApp(tester, const EditTerritoryScreen());
    await tester.enterText(find.byType(TextFormField).first, ' 12 ');
    await tester.pumpAndSettle();
    expect(find.text('Участок 12 уже есть'), findsOneWidget);
    expect(find.text('Открыть'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
  });

  uiTest('an old twin can still be edited', (tester) async {
    final twin = Territory(id: 'u', fieldNumber: '12');
    await pumpApp(
      tester,
      EditTerritoryScreen(territory: twin),
      seed: () => storage.addTerritory(twin),
    );
    await tester.enterText(find.byType(TextFormField).at(1), '2002');
    await tap(tester, find.text('Сохранить'));
    expect(
      storage.getAllTerritories().firstWhere((t) => t.id == 'u').postalCode,
      '2002',
    );
  });

  uiTest('a snack bar does not cover the save button', (tester) async {
    await pumpApp(tester, EditTerritoryScreen(territory: territory()));
    ScaffoldMessenger.of(
      tester.element(find.byType(Form)),
    ).showSnackBar(const SnackBar(content: Text('Дом удалён')));
    await tester.pumpAndSettle();
    final snackBar = find.descendant(
      of: find.byType(SnackBar),
      matching: find.byType(Material),
    );
    expect(
      tester
          .getRect(snackBar.first)
          .overlaps(tester.getRect(find.byType(FilledButton))),
      isFalse,
    );
  });

  uiTest('deleting a record can be undone, last date follows', (tester) async {
    await pumpApp(
      tester,
      TerritoryDetailScreen(territory: territory()),
      seed: () async {
        for (final day in [2, 9]) {
          await storage.addTerritoryRecord(
            TerritoryRecord(
              id: 'r$day',
              territoryId: 't',
              date: DateTime(2020, 3, day),
              notes: 'запись $day',
            ),
          );
        }
      },
    );
    expect(find.text('Последняя запись 9 марта 2020'), findsOneWidget);
    await tap(tester, find.text('Записи 2'));
    await tap(tester, find.text('запись 9'));
    await tap(tester, find.text('Удалить запись'));
    expect(find.text('Последняя запись 2 марта 2020'), findsOneWidget);
    await tap(tester, find.text('Отменить'));
    expect(find.text('Последняя запись 9 марта 2020'), findsOneWidget);
  });

  uiTest('list shows last dates and finds a house address', (tester) async {
    await pumpApp(
      tester,
      const TerritoriesScreen(),
      seed: () async {
        await storage.addTerritory(Territory(id: 'u', fieldNumber: '7'));
        await storage.addTerritoryRecord(
          TerritoryRecord(
            id: 'r',
            territoryId: 't',
            date: DateTime(2020, 3, 9),
          ),
        );
      },
    );
    expect(
      find.textContaining('Последняя запись 9 марта 2020'),
      findsOneWidget,
    );
    await tester.enterText(find.byType(TextField), 'дом 14');
    await tester.pumpAndSettle();
    expect(find.text('Участок 12'), findsOneWidget);
    expect(find.text('Участок 7'), findsNothing);
  });

  uiTest('iPhone: список участков крупным шрифтом, меню и удаление', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform_views,
        (_) async => null,
      );
      await pumpApp(tester, const TerritoriesScreen());
      expect(find.byType(FloatingActionButton), findsNothing);
      expect(find.byType(LargeTitle), findsOneWidget);
      expect(find.byTooltip('Добавить участок'), findsOneWidget);
      await tap(tester, find.byTooltip('Меню: участок 12'));
      await tap(tester, find.text('Удалить'));
      expect(find.byType(AlertDialog), findsNothing);
      await tap(tester, find.text('Отмена'));
      expect(find.text('Участок 12'), findsOneWidget);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  uiTest('300 apartments are built lazily', (tester) async {
    await pumpApp(tester, houseScreen(), flats: 300);
    final cubes = find.bySemanticsLabel(RegExp(r'^Квартира \d+:'));
    expect(cubes.evaluate().length, inExclusiveRange(0, 150));
    await tester.fling(
      find.byType(CustomScrollView),
      const Offset(0, -3000),
      8000,
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
