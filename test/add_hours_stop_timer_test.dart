import 'dart:io';

import 'package:e_stand_assistant/providers/hours_provider.dart';
import 'package:e_stand_assistant/screens/hours/add_hours_screen.dart';
import 'package:e_stand_assistant/services/storage_service.dart';
import 'package:flutter/material.dart';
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
        child: const MaterialApp(home: Scaffold()),
      ),
    );
    return provider;
  }

  Future<void> openForm(WidgetTester tester, {required bool stopOnSave}) async {
    tester.state<NavigatorState>(find.byType(Navigator)).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            AddHoursScreen(initialHours: 1, stopTimerOnSave: stopOnSave),
      ),
    );
    await tester.pumpAndSettle();
  }

  // Запись в Hive — настоящий IO, поэтому нажатие идёт через runAsync.
  Future<void> save(WidgetTester tester) async {
    await tester.runAsync(() async {
      await tester.tap(find.byIcon(Icons.check));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();
  }

  testWidgets('timer stops only when the entry is saved', (tester) async {
    final provider = await pumpApp(tester);

    await openForm(tester, stopOnSave: true);
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    expect(provider.isTimerRunning, isTrue);
    expect(provider.hourEntries, isEmpty);

    await openForm(tester, stopOnSave: true);
    await save(tester);
    expect(provider.isTimerRunning, isFalse);
    expect(provider.hourEntries.single.hours, 1);
    provider.dispose();
  });

  testWidgets('saving without the flag leaves the timer running', (
    tester,
  ) async {
    final provider = await pumpApp(tester);

    await openForm(tester, stopOnSave: false);
    await save(tester);
    expect(provider.hourEntries, hasLength(1));
    expect(provider.isTimerRunning, isTrue);
    provider.dispose();
  });
}
