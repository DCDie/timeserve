import 'dart:io';

import 'package:e_stand_assistant/models/hour_entry.dart';
import 'package:e_stand_assistant/providers/hours_provider.dart';
import 'package:e_stand_assistant/providers/settings_provider.dart';
import 'package:e_stand_assistant/providers/stand_bookings_provider.dart';
import 'package:e_stand_assistant/providers/visits_provider.dart';
import 'package:e_stand_assistant/screens/hours/add_hours_screen.dart';
import 'package:e_stand_assistant/screens/hours/hours_screen.dart';
import 'package:e_stand_assistant/services/storage_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

void main() {
  late Directory tempDir;
  late HoursProvider hours;
  late StorageService storage;

  setUpAll(() => initializeDateFormatting('ru'));

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('hours_ui_test_');
  });

  tearDown(() async {
    await Hive.close();
    await tempDir.delete(recursive: true);
  });

  Future<void> pumpHours(
    WidgetTester tester, {
    double width = 375,
    double textScale = 1,
  }) async {
    tester.view
      ..physicalSize = Size(width, 700)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      storage = StorageService(hiveDirectoryPathOverride: tempDir.path);
      await storage.init();
      await storage.addHourEntry(
        HourEntry(date: DateTime.now(), hours: 115, creditHours: 110.25),
      );
      hours = HoursProvider(storage);
    });
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: hours),
          ChangeNotifierProvider(create: (_) => VisitsProvider(storage)),
          ChangeNotifierProvider(create: (_) => SettingsProvider(storage)),
          ChangeNotifierProvider(create: (_) => StandBookingsProvider()),
        ],
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: const HoursScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openForm(WidgetTester tester) async {
    await tester.ensureVisible(find.text('Добавить часы вручную'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Добавить часы вручную'));
    await tester.pumpAndSettle();
    expect(find.byType(AddHoursScreen), findsOneWidget);
  }

  for (final width in [320.0, 375.0]) {
    for (final scale in [1.0, 1.35, 3.1]) {
      testWidgets('no overflow at width $width, text scale $scale', (
        tester,
      ) async {
        await pumpHours(tester, width: width, textScale: scale);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('selected day is passed to the form', (tester) async {
    await pumpHours(tester);
    final day = DateTime.now().subtract(const Duration(days: 40));
    hours.setSelectedDay(day);
    await tester.pumpAndSettle();
    await openForm(tester);
    expect(find.text(DateFormat('dd.MM.yyyy').format(day)), findsOneWidget);
  });

  testWidgets('guard asks only when the form is dirty', (tester) async {
    await pumpHours(tester);

    await openForm(tester);
    await tester.tap(find.byTooltip('Назад'));
    await tester.pumpAndSettle();
    expect(find.byType(AddHoursScreen), findsNothing);

    await openForm(tester);
    await tester.enterText(find.byType(TextFormField).first, '1:15');
    await tester.pump();
    await tester.tap(find.byTooltip('Назад'));
    await tester.pumpAndSettle();
    expect(find.text('Выйти без сохранения?'), findsOneWidget);
    await tester.tap(find.text('Остаться'));
    await tester.pumpAndSettle();
    expect(find.byType(AddHoursScreen), findsOneWidget);
    await tester.tap(find.byTooltip('Назад'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Выйти'));
    await tester.pumpAndSettle();
    expect(find.byType(AddHoursScreen), findsNothing);
  });

  testWidgets('more than 24 hours a day needs confirmation', (tester) async {
    await pumpHours(tester);
    await openForm(tester);
    await tester.enterText(find.byType(TextFormField).first, '115');
    await tester.tap(find.byTooltip('Сохранить'));
    await tester.pumpAndSettle();
    expect(find.text('Записать 115:00 за один день?'), findsOneWidget);
    await tester.tap(find.text('Исправить'));
    await tester.pumpAndSettle();
    expect(find.byType(AddHoursScreen), findsOneWidget);
    expect(hours.hourEntries, hasLength(1));
  });
}
