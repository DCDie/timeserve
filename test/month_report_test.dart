import 'dart:io';

import 'package:e_stand_assistant/models/hour_entry.dart';
import 'package:e_stand_assistant/models/user_settings.dart';
import 'package:e_stand_assistant/providers/hours_provider.dart';
import 'package:e_stand_assistant/providers/settings_provider.dart';
import 'package:e_stand_assistant/providers/visits_provider.dart';
import 'package:e_stand_assistant/screens/statistics/statistics_screen.dart';
import 'package:e_stand_assistant/services/storage_service.dart';
import 'package:e_stand_assistant/utils/month_report.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

void main() {
  late Directory tempDir;

  setUpAll(() => initializeDateFormatting('ru'));

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('month_report_test_');
  });

  tearDown(() async {
    await Hive.close();
    await tempDir.delete(recursive: true);
  });

  String? report({
    ServiceType type = ServiceType.regularPioneer,
    double regular = 50.5,
    double credit = 0,
    int studies = 2,
    String note = '',
  }) => monthReportText(
    month: DateTime(2026, 12),
    serviceType: type,
    regularHours: regular,
    creditHours: credit,
    studies: studies,
    note: note,
  );

  test('pioneer: regular hours, credit goes into the note', () {
    expect(report(), 'Отчёт за декабрь 2026\nЧасы: 50:30\nИзучения: 2');
    expect(
      report(regular: 40.5, credit: 10),
      'Отчёт за декабрь 2026\nЧасы: 40:30\nИзучения: 2\nПримечание: ДХД 10:00',
    );
    expect(
      report(credit: 10, note: 'Текст'),
      endsWith('\nПримечание: ДХД 10:00. Текст'),
    );
  });

  test('publisher reports participation only', () {
    const expected =
        'Отчёт за декабрь 2026\nУчастие в служении: да\nИзучения: 2';
    expect(report(type: ServiceType.publisher, regular: 0), expected);
    expect(
      report(type: ServiceType.publisher, credit: 3),
      '$expected\nПримечание: ДХД 3:00',
    );
  });

  test('nothing to send, even with a note', () {
    expect(report(regular: 0, studies: 0, note: 'x'), isNull);
  });

  test('note is added only when not blank', () {
    expect(report(note: ' отпуск '), endsWith('\nПримечание: отпуск'));
    expect(report(note: '  '), endsWith('Изучения: 2'));
  });

  testWidgets('button shares the report of the month on screen', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(375, 700)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const channel = MethodChannel('dev.fluttercommunity.plus/share');
    final calls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      calls.add(call);
      return 'ok';
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      ),
    );

    late StorageService storage;
    late HoursProvider hours;
    await tester.runAsync(() async {
      storage = StorageService(hiveDirectoryPathOverride: tempDir.path);
      await storage.init();
      await storage.addHourEntry(HourEntry(date: DateTime.now(), hours: 12.5));
      hours = HoursProvider(storage);
    });
    final settings = SettingsProvider(storage);
    settings.settings.serviceType = ServiceType.regularPioneer;
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: hours),
          ChangeNotifierProvider(create: (_) => VisitsProvider(storage)),
          ChangeNotifierProvider.value(value: settings),
        ],
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: const StatisticsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    // Месяц, выбранный на главном экране, не должен подменить часы отчёта.
    hours.setSelectedMonth(DateTime(2000, 1));
    await tester.pumpAndSettle();

    final button = find.widgetWithText(FilledButton, 'Отправить отчёт');
    Future<void> scrollToButton() async {
      await tester.scrollUntilVisible(
        button,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
    }

    await scrollToButton();
    await tester.tap(button);
    await tester.pumpAndSettle();
    final title =
        'Отчёт за ${DateFormat('LLLL yyyy', 'ru').format(DateTime.now())}';
    final args = calls.single.arguments as Map;
    expect(args['text'], '$title\nЧасы: 12:30\nИзучения: 0');
    expect(args['subject'], title);
    expect(args['originWidth'], greaterThan(0));
    expect(args['originHeight'], greaterThan(0));

    // Пустой месяц — кнопка выключена.
    final previous = find.byTooltip('Предыдущий месяц');
    await tester.scrollUntilVisible(
      previous,
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(previous);
    await tester.pumpAndSettle();
    await scrollToButton();
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
    expect(tester.takeException(), isNull);
  });
}
