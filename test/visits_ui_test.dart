import 'dart:io';

import 'package:e_stand_assistant/models/visit.dart';
import 'package:e_stand_assistant/providers/hours_provider.dart';
import 'package:e_stand_assistant/providers/settings_provider.dart';
import 'package:e_stand_assistant/providers/stand_bookings_provider.dart';
import 'package:e_stand_assistant/providers/visit_records_provider.dart';
import 'package:e_stand_assistant/providers/visits_provider.dart';
import 'package:e_stand_assistant/screens/settings/settings_screen.dart';
import 'package:e_stand_assistant/screens/statistics/statistics_screen.dart';
import 'package:e_stand_assistant/screens/visits/add_visit_screen.dart';
import 'package:e_stand_assistant/screens/visits/visit_detail_screen.dart';
import 'package:e_stand_assistant/services/storage_service.dart';
import 'package:flutter/material.dart';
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
    await tester.runAsync(() async {
      await action();
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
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

  testWidgets('deleting the visit closes the card', (tester) async {
    await pumpApp(tester);
    await push(tester, VisitDetailScreen(visit: visit));
    await tester.tap(find.byTooltip('Править'));
    await tester.pumpAndSettle();
    // Обе кнопки жмутся в настоящей зоне, чтобы удаление в Hive завершилось.
    await io(tester, () => tester.tap(find.byTooltip('Удалить посещение')));
    await io(tester, () => tester.tap(find.text('Удалить')));

    expect(find.byType(VisitDetailScreen), findsNothing);
    expect(visits.visits, isEmpty);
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

  testWidgets('login errors stay in the dialog and save nothing', (
    tester,
  ) async {
    await pumpApp(tester, home: const SettingsScreen());
    await tester.scrollUntilVisible(find.text('Войти'), 200);
    await tester.ensureVisible(find.text('Войти'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Войти'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Войти').last);
    await tester.pumpAndSettle();
    expect(find.text('Введите имя пользователя'), findsOneWidget);
    expect(find.text('Введите пароль'), findsOneWidget);

    // В тестах любой HTTP-запрос получает ответ 400.
    await tester.enterText(find.byType(TextField).at(1), 'test');
    await tester.enterText(find.byType(TextField).at(2), 'test');
    await io(tester, () => tester.tap(find.text('Войти').last));
    expect(find.textContaining('Не удалось войти'), findsOneWidget);
    expect(storage.getUserSettings().standUsername, isNull);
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
