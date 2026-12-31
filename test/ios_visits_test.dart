import 'dart:async';
import 'dart:io';

import 'package:e_stand_assistant/main.dart';
import 'package:e_stand_assistant/models/visit.dart';
import 'package:e_stand_assistant/models/visit_record.dart';
import 'package:e_stand_assistant/providers/visit_records_provider.dart';
import 'package:e_stand_assistant/providers/visits_provider.dart';
import 'package:e_stand_assistant/screens/visits/add_visit_screen.dart';
import 'package:e_stand_assistant/screens/visits/visit_detail_screen.dart';
import 'package:e_stand_assistant/screens/visits/visits_screen.dart';
import 'package:e_stand_assistant/services/storage_service.dart';
import 'package:e_stand_assistant/utils/app_accent.dart';
import 'package:e_stand_assistant/widgets/custom_app_bar.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

void main() {
  late Directory tempDir;
  late StorageService storage;
  late VisitsProvider visits;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('ios_visits_test_');
    await initializeDateFormatting('ru');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform_views, (_) async {
          return null;
        });
  });

  tearDown(() async {
    await Hive.close();
    await tempDir.delete(recursive: true);
  });

  void iosTest(String name, Future<void> Function(WidgetTester) body) {
    testWidgets(name, (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      try {
        await body(tester);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  }

  // Hive — настоящий IO, как в visits_ui_test.
  Future<void> io(WidgetTester tester, Future<void> Function() action) async {
    await tester.runAsync(action);
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  // Удаление после смахивания пишет в Hive из зоны теста, и закрытие боксов
  // ждало бы эту зону вечно: последней в каждый бокс идёт настоящая запись.
  Future<void> flushHive(WidgetTester tester) async {
    // Без await внутри: запись ждёт очередь Hive, а её двигает только pump.
    await io(tester, () async {
      unawaited(
        storage.addVisit(Visit(id: 'z', date: DateTime(2026), personName: 'я')),
      );
      unawaited(
        storage.addVisitRecord(
          VisitRecord(id: 'z', visitId: 'z', date: DateTime(2026)),
        ),
      );
    });
  }

  Future<void> pump(
    WidgetTester tester,
    Widget home, {
    bool withData = true,
    Brightness brightness = Brightness.light,
  }) async {
    await tester.runAsync(() async {
      storage = StorageService(hiveDirectoryPathOverride: tempDir.path);
      await storage.init();
      if (!withData) return;
      await storage.addVisit(
        Visit(
          id: 'v1',
          date: DateTime(2026, 3, 1),
          personName: 'Анна',
          // С номером: «Добавить» тестовым шрифтом в 320 pt не влезает.
          phone: '555',
        ),
      );
      await storage.addVisitRecord(
        VisitRecord(
          id: 'r1',
          visitId: 'v1',
          date: DateTime(2026, 3, 2),
          notes: 'Глава',
        ),
      );
    });
    visits = VisitsProvider(storage);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider.value(value: storage),
          ChangeNotifierProvider.value(value: visits),
          ChangeNotifierProvider(create: (_) => VisitRecordsProvider(storage)),
        ],
        child: MaterialApp(
          theme: buildAppTheme(brightness, AppAccent.blue),
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          supportedLocales: const [Locale('ru')],
          locale: const Locale('ru'),
          home: home,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  iosTest('список: крупный заголовок, действие в шапке, смахивание', (
    tester,
  ) async {
    await pump(tester, const VisitsScreen());
    expect(find.byType(LargeTitle), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsNothing);

    Future<void> swipe() async {
      await tester.drag(find.text('Анна'), const Offset(-600, 0));
      await tester.pumpAndSettle();
      expect(find.text('Удалить «Анна» и 1 запись?'), findsOneWidget);
    }

    await swipe();
    await io(tester, () => tester.tap(find.text('Отмена')));
    expect(visits.visits, hasLength(1));

    await io(
      tester,
      () => tester.drag(find.text('Анна'), const Offset(-600, 0)),
    );
    await io(tester, () => tester.tap(find.text('Удалить')));
    expect(tester.takeException(), isNull);
    expect(visits.visits, isEmpty);
    expect(storage.getAllVisitRecords(), isEmpty);
    expect(find.byType(LargeTitle), findsOneWidget);

    await tester.tap(find.byTooltip('Добавить посещение'));
    await tester.pumpAndSettle();
    expect(find.byType(AddVisitScreen), findsOneWidget);
    await flushHive(tester);
  });

  iosTest('карточка: смахивание записи с отменой и удаление из меню', (
    tester,
  ) async {
    await pump(tester, const VisitsScreen());
    await tester.tap(find.text('Анна'));
    await tester.pumpAndSettle();
    expect(find.byType(VisitDetailScreen), findsOneWidget);
    expect(find.byType(LargeTitle), findsOneWidget);

    await io(
      tester,
      () => tester.drag(find.text('Глава'), const Offset(-600, 0)),
    );
    expect(storage.getAllVisitRecords(), isEmpty);
    // Запись на диск и сообщение идут следом: ещё один круг.
    await io(tester, () async {});
    await io(tester, () => tester.tap(find.text('Отменить')));
    expect(storage.getAllVisitRecords().single.id, 'r1');

    await io(tester, () => tester.tap(find.byIcon(Icons.more_horiz)));
    await io(tester, () => tester.tap(find.text('Удалить посещение')));
    await io(tester, () => tester.tap(find.text('Удалить')));
    expect(find.byType(VisitDetailScreen), findsNothing);
    expect(visits.visits, isEmpty);
    await flushHive(tester);
  });

  iosTest('320 pt, текст 200%, тёмная тема', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await pump(tester, const VisitsScreen(), brightness: Brightness.dark);
    expect(tester.takeException(), isNull);
    final talk = find.byTooltip('Записать разговор: Анна');
    await Scrollable.ensureVisible(tester.element(talk), alignment: 0.5);
    await tester.pumpAndSettle();
    await tester.tap(talk);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('Закрыть'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Анна'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Назначить'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    final plan = find.text('Назначить');
    await Scrollable.ensureVisible(tester.element(plan), alignment: 0.5);
    await tester.pumpAndSettle();
    await tester.tap(plan);
    await tester.pumpAndSettle();
    expect(find.text('Через неделю'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  iosTest('пустой список', (tester) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await pump(tester, const VisitsScreen(), withData: false);
    expect(tester.takeException(), isNull);
    expect(find.byType(LargeTitle), findsOneWidget);
    expect(find.text('Добавить посещение'), findsOneWidget);
  });
}
