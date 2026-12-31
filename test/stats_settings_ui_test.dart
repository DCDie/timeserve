import 'dart:io';

import 'package:e_stand_assistant/models/hour_entry.dart';
import 'package:e_stand_assistant/models/user_settings.dart';
import 'package:e_stand_assistant/models/visit.dart';
import 'package:e_stand_assistant/providers/examinations_provider.dart';
import 'package:e_stand_assistant/providers/hours_provider.dart';
import 'package:e_stand_assistant/providers/settings_provider.dart';
import 'package:e_stand_assistant/providers/stand_auth_provider.dart';
import 'package:e_stand_assistant/providers/stand_bookings_provider.dart';
import 'package:e_stand_assistant/providers/territories_provider.dart';
import 'package:e_stand_assistant/providers/visits_provider.dart';
import 'package:e_stand_assistant/screens/settings/settings_screen.dart';
import 'package:e_stand_assistant/screens/statistics/statistics_screen.dart';
import 'package:e_stand_assistant/services/backup_service.dart';
import 'package:e_stand_assistant/services/storage_service.dart';
import 'package:e_stand_assistant/utils/month_report.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

void main() {
  late Directory dir;
  late StorageService storage;
  late VisitsProvider visits;
  late HoursProvider hours;
  final now = DateTime.now();

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('stats_ui_test_');
    await initializeDateFormatting('ru');
  });

  tearDown(() async {
    await Hive.close();
    await dir.delete(recursive: true);
  });

  Future<void> io(WidgetTester tester, Future<void> Function() action) async {
    await tester.runAsync(() async {
      await action();
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pumpAndSettle();
  }

  Future<void> pump(
    WidgetTester tester,
    Widget home, {
    Future<void> Function()? seed,
  }) async {
    tester.view
      ..physicalSize = const Size(390, 2000)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      storage = StorageService(hiveDirectoryPathOverride: dir.path);
      await storage.init();
      await seed?.call();
    });
    visits = VisitsProvider(storage);
    hours = HoursProvider(storage);
    final settings = SettingsProvider(storage);
    final bookings = StandBookingsProvider();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider.value(value: storage),
          ChangeNotifierProvider.value(value: visits),
          ChangeNotifierProvider.value(value: hours),
          ChangeNotifierProvider.value(value: settings),
          ChangeNotifierProvider.value(value: bookings),
          ChangeNotifierProvider(
            create: (_) => StandAuthProvider(settings, bookings),
          ),
          ChangeNotifierProvider(create: (_) => TerritoriesProvider(storage)),
          ChangeNotifierProvider(create: (_) => ExaminationsProvider(storage)),
        ],
        child: MaterialApp(home: home),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> seed() async {
    final settings = storage.getUserSettings()
      ..serviceType = ServiceType.regularPioneer;
    await storage.saveUserSettings(settings);
    await storage.addHourEntry(
      HourEntry(id: 'h', date: now, hours: 10, creditHours: 2),
    );
    await storage.addVisit(
      Visit(id: 'v', date: now, personName: 'Елена', isStudy: true),
    );
  }

  testWidgets('над кнопкой ровно тот текст, что отправится', (tester) async {
    await pump(tester, const StatisticsScreen(), seed: seed);
    expect(
      tester.widget<Text>(find.byKey(const Key('report'))).data,
      monthReportText(
        month: now,
        serviceType: ServiceType.regularPioneer,
        regularHours: 10,
        creditHours: 2,
        studies: 1,
        note: '',
      ),
    );
    expect(find.text('Елена'), findsOneWidget);
    expect(find.text('12:00'), findsOneWidget); // в норму
  });

  testWidgets('нечего отправлять — кнопка выключена и сказано почему', (
    tester,
  ) async {
    await pump(tester, const StatisticsScreen());
    expect(find.text('За этот месяц отправлять пока нечего'), findsOneWidget);
    final button = find.ancestor(
      of: find.text('Отправить отчёт'),
      matching: find.byWidgetPredicate((w) => w is FilledButton),
    );
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
  });

  testWidgets('изучения: вписать, потом снова считать автоматически', (
    tester,
  ) async {
    await pump(tester, const StatisticsScreen(), seed: seed);
    await tester.tap(find.text('Изучения'));
    await tester.pumpAndSettle();
    expect(find.text('Считать автоматически'), findsNothing);
    await tester.enterText(find.byType(TextField), '5');
    await tester.pump();
    // Несохранённое переспрашивает.
    await tester.tap(find.byTooltip('Закрыть'));
    await tester.pumpAndSettle();
    expect(find.text('Выйти без сохранения?'), findsOneWidget);
    await tester.tap(find.text('Остаться'));
    await tester.pumpAndSettle();
    await io(tester, () => tester.tap(find.text('Сохранить')));
    expect(find.text('Вписано вручную'), findsOneWidget);
    expect(visits.currentMonthStudies, 5);

    await tester.tap(find.text('Изучения'));
    await tester.pumpAndSettle();
    await io(tester, () => tester.tap(find.text('Считать автоматически')));
    expect(visits.currentMonthStudies, 1);
  });

  testWidgets('настройки: вернуть записи после вопроса', (tester) async {
    await pump(
      tester,
      const SettingsScreen(),
      seed: () async {
        await seed();
        await BackupService(storage).create(
          '${dir.path}/backups/before_restore_1.zip',
        );
        await storage.deleteHourEntry('h');
      },
    );
    await io(
      tester,
      () => tester.tap(find.text('Вернуть записи, что были до загрузки')),
    );
    expect(find.text('Заменить записи?'), findsOneWidget);
    expect(storage.getAllHourEntries(), isEmpty);
    await io(tester, () => tester.tap(find.text('Заменить')));
    expect(find.text('Записи загружены'), findsOneWidget);
    expect(hours.hourEntries, hasLength(1));
  });

  testWidgets('настройки помещаются в 320 px с текстом 200%', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pump(tester, const SettingsScreen(), seed: seed);
    tester.view.physicalSize = const Size(320, 640);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
