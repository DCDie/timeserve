import 'dart:async';
import 'dart:io';

import 'package:e_stand_assistant/models/territory.dart';
import 'package:e_stand_assistant/models/territory_house.dart';
import 'package:e_stand_assistant/models/territory_record.dart';
import 'package:e_stand_assistant/providers/territories_provider.dart';
import 'package:e_stand_assistant/providers/territory_houses_provider.dart';
import 'package:e_stand_assistant/providers/territory_records_provider.dart';
import 'package:e_stand_assistant/providers/visit_records_provider.dart';
import 'package:e_stand_assistant/providers/visits_provider.dart';
import 'package:e_stand_assistant/screens/territories/edit_territory_house_screen.dart';
import 'package:e_stand_assistant/screens/territories/house_detail_screen.dart';
import 'package:e_stand_assistant/screens/territories/territories_screen.dart';
import 'package:e_stand_assistant/screens/territories/territory_detail_screen.dart';
import 'package:e_stand_assistant/screens/territories/photo_viewer_screen.dart';
import 'package:e_stand_assistant/screens/territories/select_house_location_screen.dart';
import 'package:e_stand_assistant/services/storage_service.dart';
import 'package:e_stand_assistant/widgets/custom_app_bar.dart';
import 'package:e_stand_assistant/widgets/ios_controls.dart';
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

  HouseDetailScreen houseScreen() =>
      HouseDetailScreen(house: house(), territoryFieldNumber: '12');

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

  // iPhone 320 pt с крупным шрифтом; переопределение платформы снимается здесь.
  void iosTest(
    String name,
    Future<void> Function(WidgetTester) body, {
    double scale = 2,
  }) {
    uiTest(name, (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      try {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        tester.view.physicalSize = const Size(320, 700);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform_views,
          (_) async => null,
        );
        await body(tester);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  }

  Future<void> swipe(WidgetTester tester, Finder row) async {
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.drag(row, const Offset(-300, 0));
    await settle(tester);
  }

  iosTest('список: смахивание задаёт тот же вопрос', (tester) async {
    await pumpApp(tester, const TerritoriesScreen());
    await swipe(tester, find.text('Участок 12'));
    expect(find.text('Удалить участок 12?'), findsOneWidget);
    await tap(tester, find.text('Отмена'));
    expect(find.text('Участок 12'), findsOneWidget);
  });

  iosTest('участок: заголовок, «+», удаление дома и записи смахиванием', (
    tester,
  ) async {
    await pumpApp(
      tester,
      TerritoryDetailScreen(territory: territory()),
      seed: () => storage.addTerritoryRecord(
        TerritoryRecord(
          id: 'r',
          territoryId: 't',
          date: DateTime(2020, 3, 2),
          notes: 'запись',
        ),
      ),
    );
    expect(find.byType(LargeTitle), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsNothing);
    await tap(tester, find.byTooltip('Добавить дом'));
    expect(find.byType(EditTerritoryHouseScreen), findsOneWidget);
    // Подпись карты не влезает только тестовым шрифтом (квадратные буквы).
    tester.takeException();
    await tap(tester, find.byTooltip('Назад'));

    await tap(tester, find.text('Записи 1'));
    expect(find.byTooltip('Добавить дом'), findsNothing);
    await swipe(tester, find.text('запись'));
    expect(find.text('запись'), findsNothing);
    await tap(tester, find.text('Отменить'));
    expect(find.text('запись'), findsOneWidget);

    await tap(tester, find.text('Фото 0'));
    expect(find.text('Добавить фото'), findsOneWidget);
    await tap(tester, find.text('Добавить фото'));
    expect(find.text('Камера'), findsOneWidget);
    await tap(tester, find.byTooltip('Закрыть'));

    await tap(tester, find.text('Дома 1'));
    // Крупный шрифт на всех вкладках (снизу сообщения уже нет).
    ScaffoldMessenger.of(
      tester.element(find.byType(TerritoryDetailScreen)),
    ).removeCurrentSnackBar();
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    await tester.pumpAndSettle();
    for (final label in ['Записи 1', 'Фото 0', 'Дома 1']) {
      await tap(tester, find.text(label));
    }
    expect(tester.takeException(), isNull);

    await swipe(tester, find.text('Дом 14'));
    await tap(tester, find.text('Удалить'));
    expect(find.text('Дом 14'), findsNothing);
  }, scale: 1);

  iosTest('дом и лист квартиры: сетка, легенда, меню языка', (tester) async {
    await pumpApp(tester, houseScreen(), flats: 3);
    expect(find.byType(LargeTitle), findsOneWidget);
    expect(find.text('Без значка — без отметки'), findsOneWidget);
    await tap(tester, find.bySemanticsLabel('Квартира 1: без отметки'));
    expect(
      tester.getSemantics(find.bySemanticsLabel('Язык, Русский')),
      isSemantics(isButton: true, hasTapAction: true),
    );
    await tap(tester, find.text('Язык'));
    await tap(tester, find.text('Румынский').last);
    expect(
      storage
          .getApartmentsForHouse('100')
          .firstWhere((a) => a.label == '1')
          .language,
      HouseLanguage.ro,
    );
  }, scale: 1);

  iosTest('дом без квартир: крупный шрифт и правка', (tester) async {
    await pumpApp(tester, houseScreen());
    expect(find.byType(SwipeToDelete), findsNothing);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tap(tester, find.byTooltip('Править'));
    expect(find.byType(EditTerritoryHouseScreen), findsOneWidget);
    // Та же подпись карты тестовым шрифтом.
    tester.takeException();
  }, scale: 1);

  iosTest('фото и карта: стеклянные кнопки', (tester) async {
    await pumpApp(tester, const PhotoViewerScreen(photoPaths: ['нет.jpg']));
    expect(find.byTooltip('Назад'), findsOneWidget);
    await tester.pumpWidget(
      const MaterialApp(home: SelectHouseLocationScreen()),
    );
    await tester.pump();
    expect(find.text('Текущая'), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsNothing);
  });
}
