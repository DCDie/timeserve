import 'dart:io';

import 'package:e_stand_assistant/providers/hours_provider.dart';
import 'package:e_stand_assistant/services/storage_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

void main() {
  late Directory tempDir;

  Future<StorageService> openStorage() async {
    final storage = StorageService(hiveDirectoryPathOverride: tempDir.path);
    await storage.init();
    return storage;
  }

  // Имитация перезапуска приложения: боксы закрываются и читаются с диска.
  Future<StorageService> reopenStorage() async {
    await Hive.close();
    return openStorage();
  }

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('hours_timer_test_');
  });

  tearDown(() async {
    await Hive.close();
    await tempDir.delete(recursive: true);
  });

  test('running timer survives a restart, stopped timer does not', () async {
    final first = HoursProvider(await openStorage());
    first.startTimer();
    final start = first.timerStartTime!;
    first.dispose();

    final second = HoursProvider(await reopenStorage());
    expect(second.isTimerRunning, isTrue);
    // Hive хранит DateTime с точностью до миллисекунд.
    expect(
      second.timerStartTime!.millisecondsSinceEpoch,
      start.millisecondsSinceEpoch,
    );
    second.stopTimer();
    second.dispose();

    final third = HoursProvider(await reopenStorage());
    expect(third.isTimerRunning, isFalse);
    third.dispose();
  });

  test('start in the future shows zero elapsed time', () async {
    final storage = await openStorage();
    await storage.setTimerStart(DateTime.now().add(const Duration(hours: 1)));

    final provider = HoursProvider(storage);
    expect(provider.formattedTimerTime, '00:00:00');
    expect(provider.currentTimerMinutes, 0);
    provider.dispose();
  });
}
