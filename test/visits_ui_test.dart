import 'dart:io';

import 'package:e_stand_assistant/models/visit.dart';
import 'package:e_stand_assistant/models/visit_record.dart';
import 'package:e_stand_assistant/providers/hours_provider.dart';
import 'package:e_stand_assistant/providers/settings_provider.dart';
import 'package:e_stand_assistant/providers/stand_bookings_provider.dart';
import 'package:e_stand_assistant/providers/visit_records_provider.dart';
import 'package:e_stand_assistant/providers/visits_provider.dart';
import 'package:e_stand_assistant/screens/statistics/statistics_screen.dart';
import 'package:e_stand_assistant/screens/visits/add_visit_screen.dart';
import 'package:e_stand_assistant/screens/visits/visit_detail_screen.dart';
import 'package:e_stand_assistant/screens/visits/visits_screen.dart';
import 'package:e_stand_assistant/services/storage_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

void main() {
  late Directory tempDir;
  late StorageService storage;
  late VisitsProvider visits;

  late Visit visit;

  setUp(() async {
    visit = Visit(
      id: 'v1',
      date: DateTime(2026, 3, 1),
      personName: 'Анна',
      isReturnVisit: true,
    );
    tempDir = await Directory.systemTemp.createTemp('visits_ui_test_');
    await initializeDateFormatting('ru');
  });

  tearDown(() async {
    await Hive.close();
    await tempDir.delete(recursive: true);
  });

  // Hive — настоящий IO, поэтому всё, что пишет, идёт через runAsync.
  Future<void> io(WidgetTester tester, Future<void> Function() action) async {
    await tester.runAsync(action);
    // Цепочка записей продолжается в зоне теста: каждому шагу нужны и
    // настоящее время, и pump.
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  Future<void> pumpApp(WidgetTester tester, {Widget? home}) async {
    await tester.runAsync(() async {
      storage = StorageService(hiveDirectoryPathOverride: tempDir.path);
      await storage.init();
      await storage.addVisit(visit);
    });
    visits = VisitsProvider(storage);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider.value(value: storage),
          ChangeNotifierProvider.value(value: visits),
          ChangeNotifierProvider(create: (_) => VisitRecordsProvider(storage)),
          ChangeNotifierProvider(create: (_) => HoursProvider(storage)),
          ChangeNotifierProvider(create: (_) => SettingsProvider(storage)),
          ChangeNotifierProvider(create: (_) => StandBookingsProvider()),
        ],
        child: MaterialApp(home: home ?? const Scaffold()),
      ),
    );
  }

  VisitRecord record(
    String id,
    DateTime date,
    String notes, [
    String visitId = 'v1',
  ]) => VisitRecord(id: id, visitId: visitId, date: date, notes: notes);

  Future<void> push(WidgetTester tester, Widget screen) async {
    tester
        .state<NavigatorState>(find.byType(Navigator))
        .push(MaterialPageRoute<void>(builder: (_) => screen));
    await tester.pumpAndSettle();
  }

  testWidgets('card shows the data saved in the provider', (tester) async {
    await pumpApp(tester);
    await push(tester, VisitDetailScreen(visit: visit));
    expect(find.text('Изучение'), findsNothing);

    await io(
      tester,
      () => visits.updateVisit(
        Visit(id: 'v1', date: visit.date, personName: 'Анна', isStudy: true),
      ),
    );
    expect(find.text('Изучение'), findsOneWidget);
  });

  testWidgets('deleting the visit names the records and closes the card', (
    tester,
  ) async {
    await pumpApp(tester);
    await io(tester, () async {
      await storage.addVisitRecord(record('r1', DateTime(2026, 3, 2), 'Один'));
    });
    await push(tester, VisitDetailScreen(visit: visit));
    // Меню и диалог открываются в настоящей зоне: в ней пойдёт и удаление.
    await io(tester, () => tester.tap(find.byTooltip('Меню')));
    await io(tester, () => tester.tap(find.text('Удалить посещение')));
    expect(find.text('Удалить «Анна» и 1 запись?'), findsOneWidget);
    await io(tester, () => tester.tap(find.text('Удалить')));

    expect(find.byType(VisitDetailScreen), findsNothing);
    expect(visits.visits, isEmpty);
    expect(storage.getAllVisitRecords(), isEmpty);
  });

  testWidgets('search and filters combine and can be reset', (tester) async {
    await pumpApp(tester, home: const VisitsScreen());
    final today = DateTime.now();
    await io(tester, () async {
      await visits.addVisit(
        Visit(
          id: 'v2',
          date: today,
          personName: 'Борис',
          isStudy: true,
          phone: '555-77',
          houseLabelSnapshot: 'дом 14',
        ),
      );
      await storage.addVisitRecord(record('r1', today, 'Про семью', 'v2'));
    });

    Future<void> search(String text) async {
      await tester.enterText(find.byType(TextField), text);
      await tester.pumpAndSettle();
    }

    for (final query in ['бор', 'семью', '555-77', 'дом 14']) {
      await search(query);
      expect(find.text('Борис'), findsOneWidget, reason: query);
      expect(find.text('Анна'), findsNothing, reason: query);
    }

    await search('');
    final stale = find.widgetWithText(ChoiceChip, 'Давно не были');
    await tester.ensureVisible(stale);
    await tester.pumpAndSettle();
    await tester.tap(stale);
    await tester.pumpAndSettle();
    expect(find.text('Анна'), findsOneWidget);
    expect(find.text('Борис'), findsNothing);

    await search('борис');
    expect(find.text('Никого не нашли'), findsOneWidget);
    await tester.tap(find.text('Сбросить'));
    await tester.pumpAndSettle();
    expect(find.text('Анна'), findsOneWidget);
    expect(find.text('Борис'), findsOneWidget);
  });

  testWidgets('upcoming meetings come first, a past one does not', (
    tester,
  ) async {
    await pumpApp(tester, home: const VisitsScreen());
    final now = DateTime.now();
    DateTime day(int shift) => DateTime(now.year, now.month, now.day + shift);
    await io(tester, () async {
      for (final (id, name, date, meeting) in [
        ('v2', 'Поздняя', day(-50), day(9)),
        ('v3', 'Скорая', day(-60), day(2)),
        ('v4', 'Прошедшая', day(-70), day(-1)),
      ]) {
        await visits.addVisit(
          Visit(id: id, date: date, personName: name, nextMeeting: meeting),
        );
      }
    });
    double top(String name) => tester.getTopLeft(find.text(name)).dy;
    expect(top('Скорая'), lessThan(top('Поздняя')));
    // Дальше обычный порядок по последнему разговору.
    expect(top('Поздняя'), lessThan(top('Прошедшая')));
    expect(top('Прошедшая'), lessThan(top('Анна')));
    expect(find.textContaining('Встреча была'), findsOneWidget);
  });

  testWidgets(
    'talk from the list creates one record and clears a due meeting',
    (tester) async {
      visit.isReturnVisit = false;
      visit.isStudy = true;
      visit.nextMeeting = DateTime.now();
      await pumpApp(tester, home: const VisitsScreen());
      await tester.tap(find.byTooltip('Записать разговор: Анна'));
      await tester.pumpAndSettle();
      final now = DateTime.now();
      expect(storage.getAutoStudiesForMonth(now.year, now.month), 0);

      await tester.enterText(find.byType(TextField).last, 'Глава 3');
      await io(tester, () => tester.tap(find.text('Сохранить')));

      expect(storage.getAllVisitRecords().single.notes, 'Глава 3');
      expect(visits.visits.single.nextMeeting, isNull);
      expect(storage.getAutoStudiesForMonth(now.year, now.month), 1);
    },
  );

  testWidgets('a talk can be saved without text', (tester) async {
    await pumpApp(tester, home: const VisitsScreen());
    await tester.tap(find.byTooltip('Записать разговор: Анна'));
    await tester.pumpAndSettle();
    await io(tester, () => tester.tap(find.text('Сохранить')));

    expect(storage.getAllVisitRecords().single.notes, isNull);
  });

  testWidgets('undo restores the record and the studies number', (
    tester,
  ) async {
    visit.isReturnVisit = false;
    visit.isStudy = true;
    await pumpApp(tester);
    await io(tester, () async {
      await storage.addVisitRecord(record('r1', DateTime(2026, 4, 5), 'Глава'));
    });
    await push(tester, VisitDetailScreen(visit: visit));
    await tester.tap(find.text('Глава'));
    await tester.pumpAndSettle();
    await io(tester, () => tester.tap(find.text('Удалить запись')));
    expect(storage.getAllVisitRecords(), isEmpty);
    expect(storage.getAutoStudiesForMonth(2026, 4), 0);

    await io(tester, () => tester.tap(find.text('Отменить')));
    expect(storage.getAllVisitRecords().single.id, 'r1');
    expect(storage.getAutoStudiesForMonth(2026, 4), 1);
    expect(find.text('Глава'), findsOneWidget);
    // Сообщение уезжает в настоящей зоне: даём ему доехать до конца теста.
    await io(tester, () async {});
  });

  testWidgets('editing keeps every field', (tester) async {
    final meeting = DateTime(2030, 1, 2);
    visit = Visit(
      id: 'v1',
      date: DateTime(2026, 3, 1, 10, 30),
      personName: 'Анна',
      notes: 'заметка',
      isReturnVisit: true,
      isStudy: true,
      houseId: 'h',
      territoryId: 't',
      territoryFieldNumberSnapshot: '12',
      houseLabelSnapshot: '4',
      visitSource: VisitSource.house,
      phone: '555',
      nextMeeting: meeting,
    );
    await pumpApp(tester);
    await push(tester, AddVisitScreen(visit: visit));
    await tester.enterText(find.byType(TextFormField).first, 'Анна П.');
    await io(tester, () => tester.tap(find.text('Сохранить')));

    final saved = storage.getAllVisits().single;
    expect(saved.personName, 'Анна П.');
    expect(saved.date, DateTime(2026, 3, 1, 10, 30));
    expect(saved.notes, 'заметка');
    expect(saved.isReturnVisit, isTrue);
    expect(saved.isStudy, isTrue);
    expect(saved.houseId, 'h');
    expect(saved.territoryId, 't');
    expect(saved.territoryFieldNumberSnapshot, '12');
    expect(saved.houseLabelSnapshot, '4');
    expect(saved.visitSource, VisitSource.house);
    expect(saved.phone, '555');
    expect(saved.nextMeeting, meeting);
  });

  testWidgets('visit screens fit a narrow screen with large text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    visit.phone = '+373 600 00 000';
    visit.nextMeeting = DateTime(2030, 1, 2);

    await pumpApp(tester, home: const VisitsScreen());
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('Записать разговор: Анна'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('Закрыть'));
    await tester.pumpAndSettle();
    await push(tester, VisitDetailScreen(visit: visit));
    expect(tester.takeException(), isNull);
    await push(tester, AddVisitScreen(visit: visit));
    expect(tester.takeException(), isNull);
  });

  testWidgets('only a changed form asks before leaving', (tester) async {
    await pumpApp(tester);

    await push(tester, const AddVisitScreen());
    await tester.tap(find.byTooltip('Назад'));
    await tester.pumpAndSettle();
    expect(find.byType(AddVisitScreen), findsNothing);

    await push(tester, const AddVisitScreen());
    await tester.enterText(find.byType(TextFormField).first, 'Пётр');
    await tester.pump();
    await tester.tap(find.byTooltip('Назад'));
    await tester.pumpAndSettle();
    expect(find.text('Выйти без сохранения?'), findsOneWidget);
  });

  testWidgets('statistics fits a narrow screen with large text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 2400);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2.5;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await pumpApp(tester, home: const StatisticsScreen());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
