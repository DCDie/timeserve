import 'dart:convert';
import 'dart:io';

import 'package:e_stand_assistant/models/hour_entry.dart';
import 'package:e_stand_assistant/providers/hours_provider.dart';
import 'package:e_stand_assistant/providers/settings_provider.dart';
import 'package:e_stand_assistant/providers/visits_provider.dart';
import 'package:e_stand_assistant/services/storage_service.dart';
import 'package:e_stand_assistant/services/watch_sync.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

class _Storage extends StorageService {
  _Storage(String path) : super(hiveDirectoryPathOverride: path);

  bool failEntry = false;
  bool failDone = false;

  @override
  Future<void> addHourEntry(HourEntry entry) => failEntry
      ? Future.error(const FileSystemException('disk full'))
      : super.addHourEntry(entry);

  @override
  Future<void> addWatchDoneId(String id) => failDone
      ? Future.error(const FileSystemException('killed'))
      : super.addWatchDoneId(id);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('timeserve/watch');

  late Directory tempDir;
  late _Storage storage;
  late HoursProvider hours;
  late SettingsProvider settings;
  late WatchSync sync;
  late List<String> inbox;
  late List<Map<String, dynamic>> states;

  // Всё в недавнем прошлом: таймер телефона стартует с настоящим «сейчас».
  final t0 = DateTime.now().millisecondsSinceEpoch - 3600000;
  int t(int minutes) => t0 + minutes * 60000;

  Map<String, dynamic> cmd(
    String id,
    String op,
    int at, {
    int? start,
    int? minutes,
    String? day,
    String? target,
  }) => {
    'id': id,
    'op': op,
    'at': at,
    'start': ?start,
    'minutes': ?minutes,
    'day': ?day ?? (op == 'save' ? '2027-01-01' : null),
    'target': ?target,
  };

  Future<void> send(List<Map<String, dynamic>> commands) {
    inbox.addAll(commands.map(jsonEncode));
    return sync.drain();
  }

  List<String> entryIds() => [for (final e in hours.hourEntries) e.id];
  int? timer() => hours.isTimerRunning
      ? hours.timerStartTime!.millisecondsSinceEpoch
      : null;
  Future<void> phoneStart(int at) =>
      hours.setTimer(DateTime.fromMillisecondsSinceEpoch(at));

  setUp(() async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    tempDir = await Directory.systemTemp.createTemp('watch_sync_test_');
    storage = _Storage(tempDir.path);
    await storage.init();
    hours = HoursProvider(storage);
    settings = SettingsProvider(storage);
    inbox = [];
    states = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          switch (call.method) {
            case 'pending':
              return [...inbox];
            case 'done':
              final ids = (call.arguments as List).toSet();
              inbox.removeWhere(
                (raw) =>
                    raw.startsWith('{') && ids.contains(jsonDecode(raw)['id']),
              );
            case 'state':
              states.add(jsonDecode(call.arguments as String));
          }
          return null;
        });
    sync = WatchSync(storage, hours, VisitsProvider(storage), settings)
      ..start();
    await sync.drain();
  });

  tearDown(() async {
    sync.dispose();
    hours.dispose();
    await Hive.close();
    await tempDir.delete(recursive: true);
    debugDefaultTargetPlatformOverride = null;
  });

  test('rule 1, 2: duplicate delivery adds once and is acknowledged', () async {
    final save = cmd('a', 'save', t(1), minutes: 85);
    await send([save, save]);
    await send([save]);
    final entry = hours.hourEntries.single;
    expect(entry.id, 'watch-a');
    expect(entry.hours, 85 / 60);
    expect(entry.date, DateTime(2027));
    expect(inbox, isEmpty);
    expect(states.last['acked'], ['a']);
  });

  test('rule 1: entry deleted on the phone is not added again', () async {
    final save = cmd('a', 'save', t(1), minutes: 30);
    await send([save]);
    await hours.deleteHourEntry('watch-a');
    await send([save]);
    expect(entryIds(), isEmpty);
    expect(inbox, isEmpty);
  });

  test('rule 2: replay after a crash between entry and done id', () async {
    await phoneStart(t(0));
    final save = cmd('a', 'save', t(10), start: t(0), minutes: 10);
    storage.failDone = true;
    await send([save]);
    expect(entryIds(), ['watch-a']);
    expect(inbox, hasLength(1));
    storage.failDone = false;
    await sync.drain();
    expect(entryIds(), ['watch-a']);
    expect(inbox, isEmpty);
    expect(states.last['rejected'], isEmpty);
    expect(timer(), isNull);
  });

  test('order: offline start and save arrive reversed', () async {
    await send([
      cmd('b', 'save', t(10), start: t(0), minutes: 10),
      cmd('a', 'start', t(0), start: t(0)),
    ]);
    expect(timer(), isNull);
    expect(entryIds(), ['watch-b']);
    // rule 4: закончившийся таймер заново не запускается.
    await send([cmd('c', 'start', t(0), start: t(0))]);
    expect(timer(), isNull);
  });

  test('rule 4: the earlier start wins both ways', () async {
    await phoneStart(t(5));
    await send([cmd('a', 'start', t(0), start: t(0))]);
    expect(timer(), t(0));
    await send([cmd('b', 'start', t(8), start: t(8))]);
    expect(timer(), t(0));
    expect(states.last['timer'], t(0));
  });

  test('rule 5: watch stops the phone timer, but not a later one', () async {
    await phoneStart(t(0));
    await send([cmd('a', 'save', t(10), start: t(0), minutes: 10)]);
    expect(timer(), isNull);

    await phoneStart(t(30));
    await send([
      cmd('b', 'save', t(20), start: t(12), minutes: 8),
      cmd('c', 'reset', t(25), start: t(21)),
    ]);
    expect(timer(), t(30));
    expect(entryIds(), containsAll(['watch-a', 'watch-b']));
  });

  test('rule 5: an ended start leaves the running timer alone', () async {
    await phoneStart(t(0));
    hours.stopTimer(saved: true);
    await phoneStart(t(5));
    await send([
      cmd('a', 'save', t(10), start: t(0), minutes: 10),
      cmd('b', 'reset', t(11), start: t(0)),
    ]);
    expect(timer(), t(5));
    expect(states.last['rejected'], ['a']);
  });

  test('rule 4: merged starts end together, even after a restart', () async {
    await phoneStart(t(5));
    await send([
      cmd('a', 'start', t(0), start: t(0)),
      cmd('b', 'start', t(8), start: t(8)),
    ]);
    sync.dispose();
    hours.dispose();
    await Hive.close();
    storage = _Storage(tempDir.path);
    await storage.init();
    hours = HoursProvider(storage);
    settings = SettingsProvider(storage);
    sync = WatchSync(storage, hours, VisitsProvider(storage), settings)
      ..start();
    await sync.drain();

    hours.stopTimer(saved: true);
    await send([
      cmd('c', 'save', t(20), start: t(5), minutes: 15),
      cmd('d', 'save', t(21), start: t(8), minutes: 12),
    ]);
    expect(entryIds(), isEmpty);
    expect(states.last['rejected'], ['c', 'd']);
  });

  test('rule 7: undo reopens merged starts too', () async {
    await phoneStart(t(5));
    await send([
      cmd('a', 'start', t(0), start: t(0)),
      cmd('b', 'save', t(10), start: t(0), minutes: 10),
      cmd('c', 'undo', t(11), target: 'b'),
    ]);
    expect(timer(), t(0));
    expect(storage.endedTimerSaved(t(5)), isNull);
    await send([cmd('d', 'save', t(12), start: t(5), minutes: 12)]);
    expect(timer(), isNull);
    expect(entryIds(), ['watch-d']);
  });

  test('rule 6: saved on the phone, then on the watch is rejected', () async {
    await phoneStart(t(0));
    await hours.addHourEntry(
      HourEntry(id: 'p', date: DateTime(2027), hours: 1),
    );
    hours.stopTimer(saved: true);
    await send([cmd('a', 'save', t(10), start: t(0), minutes: 10)]);
    expect(entryIds(), ['p']);
    expect(states.last['rejected'], ['a']);
    expect(states.last['acked'], ['a']);
  });

  test('rule 6: reset on the phone, then saved on the watch', () async {
    await phoneStart(t(0));
    hours.resetTimer();
    await send([cmd('a', 'save', t(10), start: t(0), minutes: 10)]);
    expect(entryIds(), ['watch-a']);
    expect(states.last['rejected'], isEmpty);
  });

  test('rule 7: undo of a timer save resumes the timer', () async {
    await phoneStart(t(0));
    await send([cmd('a', 'save', t(10), start: t(0), minutes: 10)]);
    await send([cmd('b', 'undo', t(11), target: 'a')]);
    expect(entryIds(), isEmpty);
    expect(timer(), t(0));
    // Продолженный таймер снова можно записать.
    await send([cmd('c', 'save', t(12), start: t(0), minutes: 12)]);
    expect(entryIds(), ['watch-c']);
    expect(states.last['rejected'], isEmpty);
  });

  test('rule 7: undo of a manual save leaves the timer alone', () async {
    await send([cmd('a', 'save', t(1), minutes: 5)]);
    await send([cmd('b', 'undo', t(2), target: 'a')]);
    expect(entryIds(), isEmpty);
    expect(timer(), isNull);
  });

  test('rule 8: corrupt commands are acknowledged and skipped', () async {
    inbox.add('not json');
    await send([
      cmd('a', 'save', t(1), minutes: 0),
      cmd('b', 'save', t(1), minutes: 1440),
      cmd('c', 'save', t(1), minutes: 5, day: '2027-02-31'),
      {...cmd('d', 'save', t(1), minutes: 5), 'minutes': '5'},
      cmd('e', 'start', t(1)),
      cmd('f', 'what', t(1)),
      {'id': 'g', 'op': 'reset', 'at': 'x', 'start': t(0)},
      cmd('h', 'start', t(1), start: 9000000000000000),
      cmd('i', 'undo', t(1), target: 'я' * 300),
    ]);
    expect(entryIds(), isEmpty);
    expect(timer(), isNull);
    expect(inbox, ['not json']);
    expect(states.last['acked'], hasLength(9));
  });

  test('rule 8: write failure is not acknowledged and keeps order', () async {
    storage.failEntry = true;
    await send([
      cmd('a', 'save', t(1), minutes: 5),
      cmd('b', 'undo', t(2), target: 'a'),
    ]);
    expect(inbox, hasLength(2));
    expect(states.last['acked'], isEmpty);
    storage.failEntry = false;
    await sync.drain();
    expect(entryIds(), isEmpty);
    expect(inbox, isEmpty);
  });

  test('existing entries stay byte for byte', () async {
    await hours.addHourEntry(
      HourEntry(id: 'old', date: DateTime(2027), hours: 1.2345, notes: 'x'),
    );
    final file = File('${tempDir.path}/hour_entries.hive');
    final before = await file.readAsBytes();
    await phoneStart(t(0));
    await send([
      cmd('a', 'save', t(10), start: t(0), minutes: 10),
      cmd('b', 'undo', t(11), target: 'a'),
      cmd('c', 'save', t(12), minutes: 5),
    ]);
    // Файл только дописывается: старая запись не перезаписана.
    expect((await file.readAsBytes()).sublist(0, before.length), before);
  });

  test('Android: start registers the handler and drains', () async {
    sync.dispose();
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    inbox.add(jsonEncode(cmd('a', 'save', t(1), minutes: 5)));
    sync = WatchSync(storage, hours, VisitsProvider(storage), settings)
      ..start();
    await pumpEventQueue();
    expect(entryIds(), ['watch-a']);
    expect(inbox, isEmpty);

    inbox.add(jsonEncode(cmd('b', 'save', t(2), minutes: 5)));
    await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .handlePlatformMessage(
          channel.name,
          const StandardMethodCodec().encodeMethodCall(
            const MethodCall('commands'),
          ),
          (_) {},
        );
    await pumpEventQueue();
    expect(inbox, isEmpty);
    expect(states.last['acked'], ['a', 'b']);
  });

  test('state is pushed only on change', () async {
    await settings.updateServiceType(settings.settings.serviceType);
    final count = states.length;
    await sync.drain();
    await settings.updateServiceType(settings.settings.serviceType);
    await hours.loadHourEntries();
    expect(states, hasLength(count));

    await phoneStart(t(0));
    await pumpEventQueue();
    expect(states, hasLength(count + 1));
    expect(states.last['timer'], t(0));

    final now = DateTime.now();
    await hours.addHourEntry(HourEntry(date: now, hours: 1.5));
    await pumpEventQueue();
    expect(states.last['norm'], 90);
  });
}
