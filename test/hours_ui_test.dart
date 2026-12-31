import 'dart:io';

import 'package:e_stand_assistant/models/hour_entry.dart';
import 'package:e_stand_assistant/providers/hours_provider.dart';
import 'package:e_stand_assistant/providers/settings_provider.dart';
import 'package:e_stand_assistant/providers/stand_bookings_provider.dart';
import 'package:e_stand_assistant/providers/visits_provider.dart';
import 'package:e_stand_assistant/models/user_settings.dart';
import 'package:e_stand_assistant/screens/hours/hours_screen.dart';
import 'package:e_stand_assistant/services/storage_service.dart';
import 'package:e_stand_assistant/widgets/hours_calendar.dart';
import 'package:e_stand_assistant/widgets/quick_add_hours_sheet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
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
    HourEntry? entry,
    DateTime? timerStart,
    UserSettings? settings,
    StandBookingsProvider? bookings,
  }) async {
    tester.view
      ..physicalSize = Size(width, 700)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      storage = StorageService(hiveDirectoryPathOverride: tempDir.path);
      await storage.init();
      await storage.addHourEntry(
        entry ??
            HourEntry(date: DateTime.now(), hours: 115, creditHours: 110.25),
      );
      if (timerStart != null) await storage.setTimerStart(timerStart);
      if (settings != null) await storage.saveUserSettings(settings);
      hours = HoursProvider(storage);
    });
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: hours),
          ChangeNotifierProvider(create: (_) => VisitsProvider(storage)),
          ChangeNotifierProvider(create: (_) => SettingsProvider(storage)),
          ChangeNotifierProvider(
            create: (_) => bookings ?? StandBookingsProvider(),
          ),
        ],
        child: MaterialApp(
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          supportedLocales: const [Locale('ru')],
          locale: const Locale('ru'),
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

  Future<void> tapOn(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  // Запись в Hive — настоящий IO.
  Future<void> tapAndWrite(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(finder);
      await Future<void>.delayed(const Duration(milliseconds: 200));
      // Анимации, начатые здесь, должны закончиться до конца теста.
      await tester.pumpAndSettle();
    });
    await tester.pumpAndSettle();
  }

  Finder addButton(DateTime day) =>
      find.text('Добавить за ${DateFormat('d MMMM', 'ru').format(day)}');

  Finder minutesField() => find
      .descendant(
        of: find.byType(QuickAddHoursSheet),
        matching: find.byType(TextField),
      )
      .at(1);

  for (final width in [320.0, 375.0]) {
    for (final scale in [1.0, 1.35, 2.0, 3.1]) {
      testWidgets('no overflow at width $width, text scale $scale', (
        tester,
      ) async {
        await pumpHours(tester, width: width, textScale: scale);
        expect(tester.takeException(), isNull);
        await tester.drag(find.byType(ListView), const Offset(0, -3000));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('выбранный день передаётся в форму', (tester) async {
    await pumpHours(tester);
    final now = DateTime.now();
    final day = DateTime(now.year, now.month, now.day - 40);
    hours.setSelectedDay(day);
    await tester.pumpAndSettle();
    await tapOn(tester, addButton(day));
    expect(
      find.textContaining(
        DateFormat('d MMMM', 'ru').format(day),
        findRichText: true,
      ),
      findsWidgets,
    );
    await tapAndWrite(tester, find.text('1:30'));
    await tapAndWrite(tester, find.text('Сохранить'));
    expect(
      hours.hourEntries.where((e) => DateUtils.isSameDay(e.date, day)),
      hasLength(1),
    );
  });

  testWidgets('таймер через полночь пишет день запуска', (tester) async {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day - 1, 23, 59);
    await pumpHours(tester, timerStart: start);
    await tapOn(tester, find.text('Остановить и записать'));
    await tapAndWrite(tester, find.text('Сохранить'));
    expect(hours.isTimerRunning, isFalse);
    final saved = hours.hourEntries.firstWhere((e) => e.creditHours == 0);
    expect(DateUtils.isSameDay(saved.date, start), isTrue);
    expect(DateUtils.isSameDay(hours.selectedDay, start), isTrue);
  });

  testWidgets('сброс таймера спрашивает и ничего не пишет', (tester) async {
    await pumpHours(tester, timerStart: DateTime.now());
    await tapOn(tester, find.text('Сбросить'));
    await tapOn(tester, find.text('Отмена'));
    expect(hours.isTimerRunning, isTrue);
    // Весь путь внутри runAsync: await диалога должен жить в настоящей зоне,
    // иначе запись Hive не завершится.
    await tester.runAsync(() async {
      await tester.tap(find.text('Сбросить'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Сбросить').last);
      await tester.pumpAndSettle();
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();
    expect(hours.isTimerRunning, isFalse);
    expect(hours.hourEntries, hasLength(1));
  });

  testWidgets('guard asks only when the form is dirty', (tester) async {
    await pumpHours(tester);
    final open = addButton(DateTime.now());

    await tapOn(tester, open);
    await tapOn(tester, find.byTooltip('Закрыть'));
    expect(find.byType(QuickAddHoursSheet), findsNothing);

    await tapOn(tester, open);
    await tester.enterText(minutesField(), '15');
    await tester.pump();
    await tapOn(tester, find.byTooltip('Закрыть'));
    expect(find.text('Выйти без сохранения?'), findsOneWidget);
    await tapOn(tester, find.text('Остаться'));
    expect(find.byType(QuickAddHoursSheet), findsOneWidget);
    await tapOn(tester, find.byTooltip('Закрыть'));
    await tapOn(tester, find.text('Выйти'));
    expect(find.byType(QuickAddHoursSheet), findsNothing);
  });

  testWidgets('more than 24 hours a day needs confirmation', (tester) async {
    await pumpHours(tester);
    await tapOn(tester, addButton(DateTime.now()));
    await tester.enterText(
      find
          .descendant(
            of: find.byType(QuickAddHoursSheet),
            matching: find.byType(TextField),
          )
          .first,
      '115',
    );
    await tapOn(tester, find.text('Сохранить'));
    expect(find.text('Записать 115:00 за один день?'), findsOneWidget);
    await tapOn(tester, find.text('Исправить'));
    expect(find.byType(QuickAddHoursSheet), findsOneWidget);
    expect(hours.hourEntries, hasLength(1));
  });

  testWidgets('правка заметки не меняет доли часа', (tester) async {
    // 1.2345 ч: в минутах не целое.
    await pumpHours(
      tester,
      entry: HourEntry(date: DateTime.now(), hours: 1.2345, creditHours: 0.101),
    );
    await tapOn(tester, find.byIcon(Icons.edit_outlined));
    await tester.enterText(
      find.widgetWithText(TextField, 'Заметка'),
      'у парка',
    );
    await tapAndWrite(tester, find.text('Сохранить'));
    final entry = hours.hourEntries.single;
    expect(entry.notes, 'у парка');
    expect(entry.hours, 1.2345);
    expect(entry.creditHours, 0.101);
  });

  testWidgets('удаление сразу, «Отменить» возвращает итоги', (tester) async {
    await pumpHours(
      tester,
      entry: HourEntry(date: DateTime.now(), hours: 2, creditHours: 1),
    );
    await tapOn(tester, find.byIcon(Icons.edit_outlined));
    await tapAndWrite(tester, find.text('Удалить запись'));
    expect(find.byType(QuickAddHoursSheet), findsNothing);
    expect(hours.hourEntries, isEmpty);
    expect(hours.currentMonthHours, 0);

    await tapAndWrite(tester, find.text('Отменить'));
    expect(hours.hourEntries, hasLength(1));
    expect(hours.currentMonthHours, 3);
    // Строка записи и подпись под календарём.
    expect(find.text('Служение 2:00 · ДХД 1:00'), findsNWidgets(2));
  });

  testWidgets('в клетке только служение, ДХД точкой и подписью', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HoursCalendar(
            hourEntries: [
              HourEntry(date: DateTime(2026, 12, 10), hours: 2, creditHours: 1),
            ],
            month: DateTime(2026, 12),
            selectedDay: DateTime(2026, 12, 1),
            onMonthChanged: (_) {},
            onDaySelected: (_) {},
          ),
        ),
      ),
    );
    expect(find.text('2:00'), findsOneWidget);
    expect(find.text('3:00'), findsNothing);
    expect(
      find.bySemanticsLabel('10 декабря, служение 2:00, ДХД 1:00'),
      findsOneWidget,
    );
    expect(find.text('Служение 2:00 · ДХД 1:00'), findsOneWidget);
    // Число в центре клетки и с часами, и без них.
    for (final day in ['1', '10']) {
      final cell = find.ancestor(
        of: find.text(day),
        matching: find.byType(InkWell),
      );
      expect(
        tester.getCenter(find.text(day)).dy,
        closeTo(tester.getCenter(cell.first).dy, 0.5),
      );
    }
  });

  testWidgets('у каждого партнёра своя кнопка звонка', (tester) async {
    final date = DateFormat(
      'yyyy-MM-dd',
    ).format(DateTime.now().add(const Duration(days: 3)));
    final body =
        '{"status":"success","bookings":[{"slot_id":1,"application_id":1,'
        '"date":"$date","hour":10,"status":"ok","status_display":"ok",'
        '"is_past":false,"partners":['
        '{"user_id":1,"name":"Anna","phone":"111"},'
        '{"user_id":2,"name":"Boris","phone":"222"}]}]}';
    await pumpHours(
      tester,
      settings: UserSettings(standSession: 'x'),
      bookings: StandBookingsProvider(
        client: MockClient((_) async => http.Response(body, 200)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byTooltip('Позвонить: Anna'), findsOneWidget);
    expect(find.byTooltip('Позвонить: Boris'), findsOneWidget);
    // Строка записи сама не звонит.
    expect(
      tester.widget<ListTile>(find.widgetWithText(ListTile, 'Anna')).onTap,
      isNull,
    );
  });

  testWidgets('«Записать» открывает меню из четырёх пунктов', (tester) async {
    await pumpHours(tester);
    await tapOn(tester, find.byType(FloatingActionButton));
    for (final item in ['Часы', 'Разговор', 'Дом или квартира', 'Участок']) {
      expect(find.text(item), findsOneWidget);
    }
    await tapOn(tester, find.text('Часы'));
    expect(find.byType(QuickAddHoursSheet), findsOneWidget);
  });
}
