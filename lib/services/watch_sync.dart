import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;

import '../models/hour_entry.dart';
import '../providers/hours_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/visits_provider.dart';
import '../widgets/ios_glass.dart' show isIos;
import 'storage_service.dart';

/// Выполняет команды Apple Watch и Wear OS и отправляет им состояние:
/// docs/APPLE_WATCH.md, docs/WEAR_OS.md.
class WatchSync {
  static const _channel = MethodChannel('timeserve/watch');

  final StorageService _storage;
  final HoursProvider _hours;
  final VisitsProvider _visits;
  final SettingsProvider _settings;

  AppLifecycleListener? _lifecycle;
  Future<void>? _draining;
  bool _again = false;
  // Пока команды выполняются, состояние без их id часы посчитали бы дважды.
  bool _applying = false;
  String? _sent;
  Object? _hoursKey;

  WatchSync(this._storage, this._hours, this._visits, this._settings);

  void start() {
    // Нативная часть есть только на телефонах.
    if (!isIos && defaultTargetPlatform != TargetPlatform.android) return;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'commands') unawaited(drain());
    });
    _hours.addListener(_onHours);
    _visits.addListener(_onChange);
    _settings.addListener(_onChange);
    // Возврат в приложение заодно переводит месяц.
    _lifecycle = AppLifecycleListener(onResume: drain);
    drain();
  }

  void dispose() {
    if (_lifecycle == null) return;
    _lifecycle!.dispose();
    _lifecycle = null;
    _channel.setMethodCallHandler(null);
    _hours.removeListener(_onHours);
    _visits.removeListener(_onChange);
    _settings.removeListener(_onChange);
  }

  // Таймер уведомляет каждую секунду: месяц не пересчитываем, пока не
  // сменились записи или запуск.
  void _onHours() {
    final key = (_hours.hourEntries, _runningStart);
    if (key == _hoursKey) return;
    _hoursKey = key;
    _onChange();
  }

  void _onChange() {
    if (!_applying) unawaited(_push());
  }

  int? get _runningStart => _hours.isTimerRunning
      ? _hours.timerStartTime?.millisecondsSinceEpoch
      : null;

  /// Один проход за раз; запрос во время прохода запускает ещё один.
  Future<void> drain() {
    _again = true;
    return _draining ??= _drainLoop();
  }

  Future<void> _drainLoop() async {
    try {
      while (_again) {
        _again = false;
        await _pass();
      }
    } on MissingPluginException {
      // Нет нативной части: тесты.
    } catch (e) {
      debugPrint('Watch sync failed: $e');
    } finally {
      _draining = null;
    }
  }

  Future<void> _pass() async {
    final commands = <Map<String, dynamic>>[];
    for (final raw
        in await _channel.invokeListMethod<String>('pending') ?? <String>[]) {
      try {
        final command = jsonDecode(raw);
        // Без id подтверждать нечего, такие не сохраняет и натив.
        if (command case {'id': final String id} when id.isNotEmpty) {
          commands.add(command as Map<String, dynamic>);
        }
      } on FormatException catch (e) {
        debugPrint('Bad watch command: $e');
      }
    }
    int at(Map<String, dynamic> c) => c['at'] is int ? c['at'] as int : 0;
    mergeSort(commands, compare: (a, b) => at(a).compareTo(at(b)));

    final acked = <String>[];
    _applying = true;
    try {
      for (final command in commands) {
        final id = command['id'] as String;
        if (!_storage.watchDoneIds.contains(id)) {
          await _apply(id, command);
          await _storage.addWatchDoneId(id);
        }
        acked.add(id);
      }
    } catch (e) {
      // Не подтверждаем и не идём дальше: порядок команд важен.
      debugPrint('Watch command failed: $e');
    } finally {
      _applying = false;
    }
    await _push();
    if (acked.isNotEmpty) await _channel.invokeMethod('done', acked);
  }

  // id становится ключом Hive: только ASCII и не длиннее 255.
  static bool _isId(Object? v) =>
      v is String && RegExp(r'^[\x21-\x7e]{1,200}$').hasMatch(v);

  static bool _isTime(Object? v) => v is int && v > 0 && v < 8640000000000000;

  static DateTime? _day(Object? v) {
    if (v is! String || !RegExp(r'^\d{4}-\d\d-\d\d$').hasMatch(v)) return null;
    final day = DateTime.parse(v);
    // 31 февраля parse переносит в март.
    return day.day == int.parse(v.substring(8)) &&
            day.month == int.parse(v.substring(5, 7))
        ? DateTime(day.year, day.month, day.day)
        : null;
  }

  bool _hasEntry(String id) =>
      _storage.getAllHourEntries().any((e) => e.id == id);

  /// Испорченная команда просто ничего не делает; бросает только запись.
  Future<void> _apply(String id, Map<String, dynamic> command) async {
    final at = command['at'];
    final start = command['start'];
    if (!_isId(id) || !_isTime(at) || start != null && !_isTime(start)) return;
    switch (command['op']) {
      case 'start':
        if (start == null || _storage.endedTimerSaved(start as int) != null) {
          return;
        }
        final running = _runningStart;
        if (running != null && running != start) {
          // Проигравший запуск — тот же таймер.
          await _storage.setTimerAliases([
            ..._storage.timerAliases,
            start > running ? start : running,
          ]);
        }
        if (running == null || start < running) {
          await _hours.setTimer(DateTime.fromMillisecondsSinceEpoch(start));
        }
      case 'reset':
        if (start == null) return;
        // Сначала остановка: иначе повтор после сбоя счёл бы таймер чужим.
        await _stopTimer(start as int, at as int, saved: false);
        await _storage.addEndedTimer(start, false);
      case 'save':
        final minutes = command['minutes'];
        final day = _day(command['day']);
        if (minutes is! int || minutes < 1 || minutes > 1439 || day == null) {
          return;
        }
        final entryId = 'watch-$id';
        final exists = _hasEntry(entryId);
        final rejected =
            !exists &&
            start != null &&
            _storage.endedTimerSaved(start as int) == true;
        if (rejected) {
          await _storage.addWatchRejectedId(id);
        } else if (!exists) {
          if (start != null) {
            // Первым — тот, что шёл на телефоне: отмена продолжит его.
            await _storage.setWatchSaveStarts(id, [
              ...{
                if (_stops(start as int, at as int)) ...[
                  _runningStart!,
                  start,
                  ..._storage.timerAliases,
                ] else
                  start,
              },
            ]);
          }
          await _hours.addHourEntry(
            HourEntry(id: entryId, date: day, hours: minutes / 60),
          );
        }
        if (start != null) {
          await _stopTimer(start as int, at as int, saved: !rejected);
          if (!rejected) await _storage.addEndedTimer(start, true);
        }
      case 'undo':
        final target = command['target'];
        if (!_isId(target) || !_hasEntry('watch-$target')) return;
        final starts = _storage.watchSaveStarts(target as String);
        if (starts != null) {
          final first = starts.first;
          final resume = _runningStart == null || _runningStart == first;
          for (final s in starts) {
            await (resume
                ? _storage.removeEndedTimer(s)
                : _storage.unsaveEndedTimer(s));
          }
          if (_runningStart == null) {
            await _storage.setTimerAliases(starts.sublist(1));
            await _hours.setTimer(DateTime.fromMillisecondsSinceEpoch(first));
          }
        }
        await _hours.deleteHourEntry('watch-$target');
    }
  }

  /// Остановит ли команда идущий таймер. Запущенный после неё не трогаем, как и
  /// другой, когда таймер [start] уже закончился.
  bool _stops(int start, int at) {
    final running = _runningStart;
    return running != null &&
        (_hours.isRunningTimer(start) ||
            running <= at && _storage.endedTimerSaved(start) == null);
  }

  Future<void> _stopTimer(int start, int at, {required bool saved}) async {
    if (_stops(start, at)) await _hours.setTimer(null, saved: saved);
  }

  Future<void> _push() async {
    final now = DateTime.now();
    final done = _storage.watchDoneIds;
    final goal = _settings.monthlyHourGoal;
    final state = jsonEncode({
      'v': 1,
      'month': '${now.year}-${now.month.toString().padLeft(2, '0')}',
      'norm': (_hours.getHoursForMonth(now.year, now.month) * 60).round(),
      'goal': goal == null ? null : goal * 60,
      'studies': _visits.getEffectiveStudiesForMonth(now.year, now.month),
      'timer': _runningStart,
      'acked': done.length > 200 ? done.sublist(done.length - 200) : done,
      'rejected': _storage.watchRejectedIds,
    });
    if (state == _sent) return;
    _sent = state;
    try {
      await _channel.invokeMethod('state', state);
    } on MissingPluginException {
      _sent = null;
    } catch (e) {
      _sent = null;
      debugPrint('Watch state not sent: $e');
    }
  }
}
