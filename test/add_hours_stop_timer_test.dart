import 'dart:io';

import 'package:e_stand_assistant/providers/hours_provider.dart';
import 'package:e_stand_assistant/services/storage_service.dart';
import 'package:e_stand_assistant/widgets/quick_add_hours_sheet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:provider/provider.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('add_hours_timer_test_');
  });

  tearDown(() async {
    await Hive.close();
    await tempDir.delete(recursive: true);
  });

  Future<HoursProvider> pumpApp(WidgetTester tester) async {
    final provider = (await tester.runAsync(() async {
      final storage = StorageService(hiveDirectoryPathOverride: tempDir.path);
      await storage.init();
      return HoursProvider(storage)..startTimer();
    }))!;
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: provider,
        child: const MaterialApp(
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          supportedLocales: [Locale('ru')],
          locale: Locale('ru'),
          home: Scaffold(),
        ),
      ),
    );
    return provider;
  }

  Future<void> openForm(WidgetTester tester, {required bool stopOnSave}) async {
    QuickAddHoursSheet.show(
      tester.element(find.byType(Scaffold)),
      initialHours: 1,
      stopTimerOnSave: stopOnSave,
    );
    await tester.pumpAndSettle();
  }

  // Запись в Hive — настоящий IO, поэтому нажатие идёт через runAsync.
  Future<void> save(WidgetTester tester) async {
    await tester.runAsync(() async {
      await tester.tap(find.text('Сохранить'));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();
  }

  testWidgets('закрытие формы оставляет таймер, запись его останавливает', (
    tester,
  ) async {
    final provider = await pumpApp(tester);
    final start = provider.timerStartTime;

    await openForm(tester, stopOnSave: true);
    await tester.tap(find.byTooltip('Закрыть'));
    await tester.pumpAndSettle();
    expect(find.byType(QuickAddHoursSheet), findsNothing);
    expect(provider.isTimerRunning, isTrue);
    expect(provider.timerStartTime, start);
    expect(provider.hourEntries, isEmpty);

    await openForm(tester, stopOnSave: true);
    await save(tester);
    expect(provider.isTimerRunning, isFalse);
    expect(provider.hourEntries.single.hours, 1);
    provider.dispose();
  });

  testWidgets('обычная запись не трогает таймер', (tester) async {
    final provider = await pumpApp(tester);

    await openForm(tester, stopOnSave: false);
    await save(tester);
    expect(provider.hourEntries, hasLength(1));
    expect(provider.isTimerRunning, isTrue);
    provider.dispose();
  });

  testWidgets('таймер записан с часов: форма не пишет вторую запись', (
    tester,
  ) async {
    final provider = await pumpApp(tester);
    await openForm(tester, stopOnSave: true);
    await tester.runAsync(() async {
      await provider.setTimer(null, saved: true);
      provider.startTimer();
    });
    final newer = provider.timerStartTime;

    await save(tester);
    expect(find.text('Этот таймер уже записан на часах'), findsOneWidget);
    expect(provider.hourEntries, isEmpty);
    expect(provider.timerStartTime, newer);
    provider.dispose();
  });

  testWidgets('таймер сброшен без записи: запись есть, новый таймер идёт', (
    tester,
  ) async {
    final provider = await pumpApp(tester);
    await openForm(tester, stopOnSave: true);
    await tester.runAsync(() async {
      await provider.setTimer(null);
      await Future<void>.delayed(const Duration(milliseconds: 5));
      provider.startTimer();
    });

    await save(tester);
    expect(provider.hourEntries, hasLength(1));
    expect(provider.isTimerRunning, isTrue);
    provider.dispose();
  });
}
