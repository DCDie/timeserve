import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

import '../models/hour_entry.dart';
import '../models/visit.dart';
import '../models/examination.dart';
import '../models/territory.dart';
import '../models/territory_house.dart';
import '../models/user_settings.dart';
import '../models/visit_record.dart';
import '../models/territory_record.dart';
import '../utils/photo_storage.dart';

abstract class StorageInitializationException implements Exception {
  final String message;
  final Object? cause;
  final StackTrace? originalStackTrace;

  const StorageInitializationException({
    required this.message,
    this.cause,
    this.originalStackTrace,
  });

  String get userTitle;
  String get userMessage;

  @override
  String toString() => '$runtimeType: $message';
}

class StorageBoxOpenException extends StorageInitializationException {
  final String boxName;

  const StorageBoxOpenException({
    required this.boxName,
    required String message,
    Object? cause,
    StackTrace? originalStackTrace,
  }) : super(
         message: message,
         cause: cause,
         originalStackTrace: originalStackTrace,
       );

  @override
  String get userTitle => 'Ошибка чтения данных';

  @override
  String get userMessage =>
      'Не удалось открыть локальное хранилище ($boxName). '
      'Данные не были удалены. Попробуйте перезапустить приложение.';
}

class StorageMigrationException extends StorageInitializationException {
  final int fromVersion;
  final int toVersion;
  final String? backupPath;

  const StorageMigrationException({
    required this.fromVersion,
    required this.toVersion,
    required String message,
    this.backupPath,
    Object? cause,
    StackTrace? originalStackTrace,
  }) : super(
         message: message,
         cause: cause,
         originalStackTrace: originalStackTrace,
       );

  @override
  String get userTitle => 'Ошибка миграции данных';

  @override
  String get userMessage {
    final backupInfo = backupPath == null
        ? ''
        : '\nРезервная копия: $backupPath';
    return 'Не удалось безопасно конвертировать данные со схемы '
        '$fromVersion на $toVersion.$backupInfo\n'
        'Исходные данные не удалены.';
  }
}

class StorageUnknownInitializationException
    extends StorageInitializationException {
  const StorageUnknownInitializationException({
    required String message,
    Object? cause,
    StackTrace? originalStackTrace,
  }) : super(
         message: message,
         cause: cause,
         originalStackTrace: originalStackTrace,
       );

  @override
  String get userTitle => 'Ошибка инициализации';

  @override
  String get userMessage =>
      'Произошла неизвестная ошибка при запуске хранилища. '
      'Данные не были удалены.';
}

class ServiceYearPeriod {
  final DateTime start;
  final DateTime end;

  const ServiceYearPeriod({required this.start, required this.end});
}

class StorageService {
  static const int _defaultStorageSchemaVersion = 1;
  static const int _targetStorageSchemaVersion = 2;

  static const String _hourEntriesBox = 'hour_entries';
  static const String _visitsBox = 'visits';
  static const String _examinationsBox = 'examinations';
  static const String _territoriesBox = 'territories';
  static const String _settingsBox = 'settings';
  static const String _settingsKey = 'user_settings';
  static const String _visitRecordsBox = 'visit_records';
  static const String _territoryRecordsBox = 'territory_records';
  static const String _territoryHousesBox = 'territory_houses';
  static const String _manualMonthlyStudiesBox = 'manual_monthly_studies';
  static const String _manualMonthlyHourCreditBox =
      'manual_monthly_hour_credit';
  static const String _manualMonthlyHoursBox = 'manual_monthly_hours';
  static const String _manualMonthlyNotesBox = 'manual_monthly_notes';
  static const String _storageMetaBox = 'storage_meta';
  static const String _storageSchemaVersionKey = 'storage_schema_version';
  static const String _lastMigrationStatusKey = 'last_migration_status';
  static const String _lastMigrationAtKey = 'last_migration_at';
  static const String _lastMigrationBackupPathKey =
      'last_migration_backup_path';
  static const String _timerStartKey = 'timer_start';
  static const String _watchDoneKey = 'watch_done';
  static const String _watchRejectedKey = 'watch_rejected';
  static const String _watchSavesKey = 'watch_saves';
  static const String _endedTimersKey = 'ended_timers';
  static const String _timerAliasesKey = 'timer_aliases';

  final String? _hiveDirectoryPathOverride;
  final bool _forceMigrationFailureForTesting;
  final int? _targetSchemaVersionOverrideForTesting;
  String? _resolvedHiveDirectoryPath;

  StorageService({
    String? hiveDirectoryPathOverride,
    bool forceMigrationFailureForTesting = false,
    int? targetSchemaVersionOverrideForTesting,
  }) : _hiveDirectoryPathOverride = hiveDirectoryPathOverride,
       _forceMigrationFailureForTesting = forceMigrationFailureForTesting,
       _targetSchemaVersionOverrideForTesting =
           targetSchemaVersionOverrideForTesting;

  /// Растёт при любом изменении записей посещений: от них зависит статистика.
  final ValueNotifier<int> visitRecordsRevision = ValueNotifier(0);

  Box<HourEntry>? _hourEntriesBoxInstance;
  Box<Visit>? _visitsBoxInstance;
  Box<Examination>? _examinationsBoxInstance;
  Box<Territory>? _territoriesBoxInstance;
  Box? _settingsBoxInstance;
  Box<VisitRecord>? _visitRecordsBoxInstance;
  Box<TerritoryRecord>? _territoryRecordsBoxInstance;
  Box<TerritoryHouse>? _territoryHousesBoxInstance;
  Box<int>? _manualMonthlyStudiesBoxInstance;
  Box<double>? _manualMonthlyHourCreditBoxInstance;
  Box<double>? _manualMonthlyHoursBoxInstance;
  Box<String>? _manualMonthlyNotesBoxInstance;
  Box<dynamic>? _storageMetaBoxInstance;

  Future<void> init() async {
    try {
      await _initializeHive();
      _registerAdapters();
      await _openBoxesSafely();
      await _runPendingMigrations();
      await _runLegacyManualMonthlyMigration();
    } on StorageInitializationException {
      rethrow;
    } catch (e, stackTrace) {
      throw StorageUnknownInitializationException(
        message: 'Unexpected storage initialization error',
        cause: e,
        originalStackTrace: stackTrace,
      );
    }

    // Initialize default settings if not exists
    if (_settingsBoxInstance?.get(_settingsKey) == null) {
      await saveUserSettings(UserSettings());
    }
  }

  Future<void> _initializeHive() async {
    if (_hiveDirectoryPathOverride != null) {
      _resolvedHiveDirectoryPath = _hiveDirectoryPathOverride;
      Hive.init(_hiveDirectoryPathOverride);
      PhotoStorage.init(_hiveDirectoryPathOverride);
      return;
    }
    await Hive.initFlutter();
    final docsDir = await getApplicationDocumentsDirectory();
    _resolvedHiveDirectoryPath = docsDir.path;
    PhotoStorage.init(docsDir.path);
  }

  void _registerAdapterIfNeeded<T>(TypeAdapter<T> adapter) {
    if (!Hive.isAdapterRegistered(adapter.typeId)) {
      Hive.registerAdapter<T>(adapter);
    }
  }

  void _registerAdapters() {
    _registerAdapterIfNeeded(HourEntryAdapter());
    _registerAdapterIfNeeded(VisitAdapter());
    _registerAdapterIfNeeded(VisitSourceAdapter());
    _registerAdapterIfNeeded(ExaminationAdapter());
    _registerAdapterIfNeeded(TerritoryAdapter());
    _registerAdapterIfNeeded(HouseUnitTypeAdapter());
    _registerAdapterIfNeeded(HouseLanguageAdapter());
    _registerAdapterIfNeeded(TerritoryHouseAdapter());
    _registerAdapterIfNeeded(UserSettingsAdapter());
    _registerAdapterIfNeeded(ServiceTypeAdapter());
    _registerAdapterIfNeeded(VisitRecordAdapter());
    _registerAdapterIfNeeded(TerritoryRecordAdapter());
  }

  Future<Box<T>> _openBoxOrThrow<T>(String boxName) async {
    try {
      return await Hive.openBox<T>(boxName);
    } catch (e, stackTrace) {
      throw StorageBoxOpenException(
        boxName: boxName,
        message: 'Failed to open box "$boxName"',
        cause: e,
        originalStackTrace: stackTrace,
      );
    }
  }

  Future<Box<dynamic>> _openDynamicBoxOrThrow(String boxName) async {
    try {
      return await Hive.openBox(boxName);
    } catch (e, stackTrace) {
      throw StorageBoxOpenException(
        boxName: boxName,
        message: 'Failed to open box "$boxName"',
        cause: e,
        originalStackTrace: stackTrace,
      );
    }
  }

  Future<void> _openBoxesSafely() async {
    _hourEntriesBoxInstance = await _openBoxOrThrow<HourEntry>(_hourEntriesBox);
    _visitsBoxInstance = await _openBoxOrThrow<Visit>(_visitsBox);
    _examinationsBoxInstance = await _openBoxOrThrow<Examination>(
      _examinationsBox,
    );
    _territoriesBoxInstance = await _openBoxOrThrow<Territory>(_territoriesBox);
    _settingsBoxInstance = await _openDynamicBoxOrThrow(_settingsBox);
    _visitRecordsBoxInstance = await _openBoxOrThrow<VisitRecord>(
      _visitRecordsBox,
    );
    _territoryRecordsBoxInstance = await _openBoxOrThrow<TerritoryRecord>(
      _territoryRecordsBox,
    );
    _territoryHousesBoxInstance = await _openBoxOrThrow<TerritoryHouse>(
      _territoryHousesBox,
    );
    _manualMonthlyStudiesBoxInstance = await _openBoxOrThrow<int>(
      _manualMonthlyStudiesBox,
    );
    _manualMonthlyHourCreditBoxInstance = await _openBoxOrThrow<double>(
      _manualMonthlyHourCreditBox,
    );
    _manualMonthlyHoursBoxInstance = await _openBoxOrThrow<double>(
      _manualMonthlyHoursBox,
    );
    _manualMonthlyNotesBoxInstance = await _openBoxOrThrow<String>(
      _manualMonthlyNotesBox,
    );
    _storageMetaBoxInstance = await _openDynamicBoxOrThrow(_storageMetaBox);
  }

  int get _targetSchemaVersion =>
      _targetSchemaVersionOverrideForTesting ?? _targetStorageSchemaVersion;

  Future<void> _runPendingMigrations() async {
    final metaBox = _storageMetaBoxInstance;
    if (metaBox == null) {
      throw const StorageUnknownInitializationException(
        message: 'Meta box is not initialized',
      );
    }

    final rawVersion = metaBox.get(_storageSchemaVersionKey);
    final currentVersion = rawVersion is int
        ? rawVersion
        : _defaultStorageSchemaVersion;

    if (currentVersion >= _targetSchemaVersion) {
      return;
    }

    final backupPath = await _createPreMigrationBackup(
      fromVersion: currentVersion,
      toVersion: _targetSchemaVersion,
    );
    await metaBox.put(_lastMigrationBackupPathKey, backupPath);

    try {
      if (currentVersion < 2 && _targetSchemaVersion >= 2) {
        await _migrateV1ToV2();
      }

      await metaBox.put(_storageSchemaVersionKey, _targetSchemaVersion);
      await metaBox.put(_lastMigrationStatusKey, 'success');
      await metaBox.put(_lastMigrationAtKey, DateTime.now().toIso8601String());
    } catch (e, stackTrace) {
      await metaBox.put(_lastMigrationStatusKey, 'failed');
      await metaBox.put(_lastMigrationAtKey, DateTime.now().toIso8601String());
      throw StorageMigrationException(
        fromVersion: currentVersion,
        toVersion: _targetSchemaVersion,
        backupPath: backupPath,
        message:
            'Migration failed from v$currentVersion to v$_targetSchemaVersion',
        cause: e,
        originalStackTrace: stackTrace,
      );
    }
  }

  Future<void> _migrateV1ToV2() async {
    if (_forceMigrationFailureForTesting) {
      throw StateError('Forced migration failure for testing');
    }

    // Validate that legacy visits can still be read by the new model.
    final visits = getAllVisits();
    for (final visit in visits) {
      visit.personName;
      visit.visitSource;
    }
  }

  bool _isHiveStorageFile(FileSystemEntity entity) {
    if (entity is! File) return false;
    final fileName = path.basename(entity.path).toLowerCase();
    return fileName.endsWith('.hive') ||
        fileName.endsWith('.lock') ||
        fileName.endsWith('.log');
  }

  Future<Directory> _resolveBackupRootDirectory() async {
    if (_hiveDirectoryPathOverride != null) {
      return Directory(path.join(_hiveDirectoryPathOverride, 'hive_backups'));
    }
    final docsDir = await getApplicationDocumentsDirectory();
    return Directory(path.join(docsDir.path, 'hive_backups'));
  }

  Future<String?> _createPreMigrationBackup({
    required int fromVersion,
    required int toVersion,
  }) async {
    final hivePath = _resolvedHiveDirectoryPath;
    if (hivePath == null) return null;

    final sourceDirectory = Directory(hivePath);
    if (!await sourceDirectory.exists()) return null;

    final hiveFiles = sourceDirectory
        .listSync()
        .where(_isHiveStorageFile)
        .whereType<File>()
        .toList();
    if (hiveFiles.isEmpty) return null;

    final backupRoot = await _resolveBackupRootDirectory();
    await backupRoot.create(recursive: true);

    final timestamp = DateTime.now().toIso8601String().replaceAll(':', '-');
    final backupDirectory = Directory(
      path.join(
        backupRoot.path,
        'migration_v${fromVersion}_to_v${toVersion}_$timestamp',
      ),
    );
    await backupDirectory.create(recursive: true);

    for (final file in hiveFiles) {
      await file.copy(
        path.join(backupDirectory.path, path.basename(file.path)),
      );
    }

    return backupDirectory.path;
  }

  @visibleForTesting
  int? get storageSchemaVersionForTesting {
    final value = _storageMetaBoxInstance?.get(_storageSchemaVersionKey);
    return value is int ? value : null;
  }

  @visibleForTesting
  String? get lastMigrationAtForTesting =>
      _storageMetaBoxInstance?.get(_lastMigrationAtKey) as String?;

  @visibleForTesting
  String? get lastMigrationStatusForTesting =>
      _storageMetaBoxInstance?.get(_lastMigrationStatusKey) as String?;

  @visibleForTesting
  String? get lastMigrationBackupPathForTesting =>
      _storageMetaBoxInstance?.get(_lastMigrationBackupPathKey) as String?;

  @visibleForTesting
  Future<void> setStorageSchemaVersionForTesting(int version) async {
    await _storageMetaBoxInstance?.put(_storageSchemaVersionKey, version);
  }

  // Running hours timer
  DateTime? get timerStart =>
      _storageMetaBoxInstance?.get(_timerStartKey) as DateTime?;

  Future<void> setTimerStart(DateTime? value) async {
    if (value == null) {
      await _storageMetaBoxInstance?.delete(_timerStartKey);
    } else {
      await _storageMetaBoxInstance?.put(_timerStartKey, value);
    }
  }

  // Apple Watch, правила — docs/APPLE_WATCH.md.
  List<dynamic> _metaList(String key) =>
      (_storageMetaBoxInstance?.get(key) as List?) ?? const [];

  /// Дописывает в конец и оставляет последние [limit].
  Future<void> _putLast(String key, List<dynamic> items, int limit) async {
    await _storageMetaBoxInstance?.put(
      key,
      items.length > limit ? items.sublist(items.length - limit) : items,
    );
  }

  List<String> get watchDoneIds => _metaList(_watchDoneKey).cast<String>();

  Future<void> addWatchDoneId(String id) =>
      _putLast(_watchDoneKey, [...watchDoneIds, id], 500);

  List<String> get watchRejectedIds =>
      _metaList(_watchRejectedKey).cast<String>();

  Future<void> addWatchRejectedId(String id) => _putLast(_watchRejectedKey, [
    ...watchRejectedIds.where((e) => e != id),
    id,
  ], 20);

  /// Запуски таймеров, из которых часы сделали запись: нужны для отмены.
  List<int>? watchSaveStarts(String id) {
    for (final item in _metaList(_watchSavesKey).cast<List>()) {
      if (item.first == id) return item.sublist(1).cast<int>();
    }
    return null;
  }

  Future<void> setWatchSaveStarts(String id, List<int> starts) =>
      _putLast(_watchSavesKey, [
        ..._metaList(_watchSavesKey).where((e) => (e as List).first != id),
        [id, ...starts],
      ], 50);

  /// Другие запуски идущего таймера: слиты с ним, закончатся вместе.
  List<int> get timerAliases => _metaList(_timerAliasesKey).cast<int>();

  Future<void> setTimerAliases(List<int> starts) =>
      _putLast(_timerAliasesKey, starts, 50);

  /// null — таймер с этим запуском не заканчивался.
  bool? endedTimerSaved(int start) {
    for (final item in _metaList(_endedTimersKey).cast<List>()) {
      if (item[0] == start) return item[1] as bool;
    }
    return null;
  }

  /// Уже записанный таймер остаётся записанным.
  Future<void> addEndedTimer(int start, bool saved) =>
      _putEndedTimer(start, saved || endedTimerSaved(start) == true);

  /// После отмены записи.
  Future<void> unsaveEndedTimer(int start) => _putEndedTimer(start, false);

  /// Отмена продолжила таймер.
  Future<void> removeEndedTimer(int start) => _putLast(_endedTimersKey, [
    ..._metaList(_endedTimersKey).where((e) => (e as List)[0] != start),
  ], 50);

  Future<void> _putEndedTimer(int start, bool saved) =>
      _putLast(_endedTimersKey, [
        ..._metaList(_endedTimersKey).where((e) => (e as List)[0] != start),
        [start, saved],
      ], 50);

  // Hour Entries
  List<HourEntry> getAllHourEntries() {
    return _hourEntriesBoxInstance?.values.toList() ?? [];
  }

  Future<void> addHourEntry(HourEntry entry) async {
    if (_hourEntriesBoxInstance == null) {
      throw Exception('Hour entries box is not initialized');
    }
    await _hourEntriesBoxInstance!.put(entry.id, entry);
  }

  Future<void> updateHourEntry(HourEntry entry) async {
    await _hourEntriesBoxInstance?.put(entry.id, entry);
  }

  Future<void> deleteHourEntry(String id) async {
    await _hourEntriesBoxInstance?.delete(id);
  }

  double getCurrentMonthHours() {
    final now = DateTime.now();
    return getHoursForMonth(now.year, now.month);
  }

  DateTime _serviceYearStartFor(DateTime referenceDate) {
    final startYear = referenceDate.month >= 9
        ? referenceDate.year
        : referenceDate.year - 1;
    return DateTime(startYear, 9, 1);
  }

  DateTime _nextServiceYearStartFor(DateTime referenceDate) {
    final start = _serviceYearStartFor(referenceDate);
    return DateTime(start.year + 1, 9, 1);
  }

  ServiceYearPeriod getServiceYearPeriod({DateTime? referenceDate}) {
    final ref = referenceDate ?? DateTime.now();
    final start = _serviceYearStartFor(ref);
    final end = DateTime(start.year + 1, 8, 31);
    return ServiceYearPeriod(start: start, end: end);
  }

  DateTime getServiceYearStart({DateTime? referenceDate}) {
    return getServiceYearPeriod(referenceDate: referenceDate).start;
  }

  DateTime getServiceYearEnd({DateTime? referenceDate}) {
    return getServiceYearPeriod(referenceDate: referenceDate).end;
  }

  bool _isWithinServiceYear(DateTime date, DateTime referenceDate) {
    final start = _serviceYearStartFor(referenceDate);
    final nextStart = _nextServiceYearStartFor(referenceDate);
    return !date.isBefore(start) && date.isBefore(nextStart);
  }

  String _monthKey(int year, int month) {
    return '$year-${month.toString().padLeft(2, '0')}';
  }

  DateTime? _parseMonthKey(String key) {
    final parts = key.split('-');
    if (parts.length != 2) {
      return null;
    }
    final year = int.tryParse(parts[0]);
    final month = int.tryParse(parts[1]);
    if (year == null || month == null || month < 1 || month > 12) {
      return null;
    }
    return DateTime(year, month);
  }

  double getHoursForMonth(int year, int month) {
    final monthEntries = getAllHourEntries()
        .where((e) => e.date.year == year && e.date.month == month);
    final regularHours = monthEntries.fold(0.0, (sum, e) => sum + e.hours);
    final totalCredit = monthEntries.fold(
      0.0,
      (sum, e) => sum + e.creditHours,
    );
    return _applyMonthlyHourCap(regularHours, totalCredit);
  }

  /// Sum of raw regular `HourEntry.hours` for the month, without the
  /// monthly cap and without DHD. Used for the "Обычные часы" card so
  /// the user can see how many real working hours they have logged
  /// separately from the capped total and from the DHD credit.
  double getRegularEntryHoursForMonth(int year, int month) {
    return getAllHourEntries()
        .where((e) => e.date.year == year && e.date.month == month)
        .fold(0.0, (sum, e) => sum + e.hours);
  }

  /// Sum of raw regular `HourEntry.hours` for the entire service year
  /// (Sept 1 → Aug 31), without per-month cap. Companion to
  /// [getRegularEntryHoursForMonth] for the yearly summary.
  double getRegularEntryHoursForServiceYear({DateTime? referenceDate}) {
    final ref = referenceDate ?? DateTime.now();
    return getAllHourEntries()
        .where((e) => _isWithinServiceYear(e.date, ref))
        .fold(0.0, (sum, e) => sum + e.hours);
  }

  /// Sum of raw DHD/credit hours recorded for the month, without the
  /// statistics cap — used for display, not for totals.
  double getCreditHoursForMonth(int year, int month) {
    return getAllHourEntries()
        .where((e) => e.date.year == year && e.date.month == month)
        .fold(0.0, (sum, e) => sum + e.creditHours);
  }

  /// Apply the JW pioneer monthly hour cap rule:
  ///   - if regular hours exceed 55, DHD credit is ignored entirely;
  ///   - otherwise regular + credit is capped at 55.
  static double _applyMonthlyHourCap(double regularHours, double creditHours) {
    const monthlyCap = 55.0;
    if (regularHours > monthlyCap) {
      return regularHours;
    }
    final total = regularHours + creditHours;
    return total > monthlyCap ? monthlyCap : total;
  }

  double getHoursForYear(int year) {
    final monthsInYear = <String>{};
    for (final entry in getAllHourEntries()) {
      if (entry.date.year != year) continue;
      monthsInYear.add(
        '${entry.date.year}-${entry.date.month.toString().padLeft(2, '0')}',
      );
    }

    var total = 0.0;
    for (final key in monthsInYear) {
      final monthDate = _parseMonthKey(key);
      if (monthDate == null) continue;
      total += getHoursForMonth(monthDate.year, monthDate.month);
    }
    return total;
  }

  double getCurrentYearHours() {
    final now = DateTime.now();
    return getHoursForYear(now.year);
  }

  double getHoursForServiceYear({DateTime? referenceDate}) {
    final ref = referenceDate ?? DateTime.now();
    final monthsInRange = <String>{};
    for (final entry in getAllHourEntries()) {
      if (!_isWithinServiceYear(entry.date, ref)) continue;
      monthsInRange.add(
        '${entry.date.year}-${entry.date.month.toString().padLeft(2, '0')}',
      );
    }
    var total = 0.0;
    for (final key in monthsInRange) {
      final monthDate = _parseMonthKey(key);
      if (monthDate == null) continue;
      total += getHoursForMonth(monthDate.year, monthDate.month);
    }
    return total;
  }

  double getCurrentServiceYearHours() {
    return getHoursForServiceYear(referenceDate: DateTime.now());
  }

  // Visits
  List<Visit> getAllVisits() {
    return _visitsBoxInstance?.values.toList() ?? [];
  }

  List<Visit> getVisitsForHouse(String houseId) {
    final visits = getAllVisits()
        .where((visit) => visit.houseId == houseId)
        .toList();
    visits.sort((a, b) => b.date.compareTo(a.date));
    return visits;
  }

  Future<void> addVisit(Visit visit) async {
    await _visitsBoxInstance?.put(visit.id, visit);
  }

  Future<void> updateVisit(Visit visit) async {
    await _visitsBoxInstance?.put(visit.id, visit);
  }

  Future<void> deleteVisit(String id) async {
    await _visitsBoxInstance?.delete(id);
    for (final record in getVisitRecords(id)) {
      await deleteVisitRecord(record.id);
    }
  }

  int getCurrentMonthReturnVisits() {
    final now = DateTime.now();
    return getReturnVisitsForMonth(now.year, now.month);
  }

  int getReturnVisitsForMonth(int year, int month) {
    final visits = getAllVisits().where((v) => v.isReturnVisit).toList();
    final visitRecords = getAllVisitRecords();
    final Set<String> countedVisitIds = {};

    for (var visit in visits) {
      // Count if visit was created in this month
      if (visit.date.year == year && visit.date.month == month) {
        countedVisitIds.add(visit.id);
      } else {
        // Count if visit received notes (VisitRecord with notes) in this month
        final recordsForVisit = visitRecords
            .where(
              (r) =>
                  r.visitId == visit.id &&
                  r.notes != null &&
                  r.notes!.isNotEmpty,
            )
            .where((r) => r.date.year == year && r.date.month == month);
        if (recordsForVisit.isNotEmpty) {
          countedVisitIds.add(visit.id);
        }
      }
    }

    return countedVisitIds.length;
  }

  int getCurrentMonthStudies() {
    final now = DateTime.now();
    return getEffectiveStudiesForMonth(now.year, now.month);
  }

  int getStudiesForMonth(int year, int month) {
    return getEffectiveStudiesForMonth(year, month);
  }

  int getCurrentYearReturnVisits() {
    final now = DateTime.now();
    return getReturnVisitsForYear(now.year);
  }

  int getReturnVisitsForYear(int year) {
    final visits = getAllVisits().where((v) => v.isReturnVisit).toList();
    final visitRecords = getAllVisitRecords();
    final Set<String> countedVisitIds = {};

    for (var visit in visits) {
      // Count if visit was created in this year
      if (visit.date.year == year) {
        countedVisitIds.add(visit.id);
      } else {
        // Count if visit received notes (VisitRecord with notes) in this year
        final recordsForVisit = visitRecords
            .where(
              (r) =>
                  r.visitId == visit.id &&
                  r.notes != null &&
                  r.notes!.isNotEmpty,
            )
            .where((r) => r.date.year == year);
        if (recordsForVisit.isNotEmpty) {
          countedVisitIds.add(visit.id);
        }
      }
    }

    return countedVisitIds.length;
  }

  int getCurrentYearStudies() {
    final now = DateTime.now();
    return getStudiesForYear(now.year);
  }

  int getStudiesForYear(int year) {
    var total = 0;
    for (var month = 1; month <= 12; month++) {
      total += getEffectiveStudiesForMonth(year, month);
    }
    return total;
  }

  int getStudiesForServiceYear({DateTime? referenceDate}) {
    final ref = referenceDate ?? DateTime.now();
    var total = 0;
    final period = getServiceYearPeriod(referenceDate: ref);
    var cursor = DateTime(period.start.year, period.start.month);
    for (var i = 0; i < 12; i++) {
      total += getEffectiveStudiesForMonth(cursor.year, cursor.month);
      cursor = DateTime(cursor.year, cursor.month + 1);
    }
    return total;
  }

  int getCurrentServiceYearStudies() {
    return getStudiesForServiceYear(referenceDate: DateTime.now());
  }

  // Examinations
  List<Examination> getAllExaminations() {
    return _examinationsBoxInstance?.values.toList() ?? [];
  }

  Future<void> addExamination(Examination examination) async {
    await _examinationsBoxInstance?.put(examination.id, examination);
  }

  Future<void> updateExamination(Examination examination) async {
    await _examinationsBoxInstance?.put(examination.id, examination);
  }

  Future<void> deleteExamination(String id) async {
    await _examinationsBoxInstance?.delete(id);
  }

  List<Examination> getCurrentMonthExaminations() {
    final now = DateTime.now();
    return getAllExaminations()
        .where((e) => e.date.year == now.year && e.date.month == now.month)
        .toList();
  }

  // Territories
  List<Territory> getAllTerritories() {
    return _territoriesBoxInstance?.values.toList() ?? [];
  }

  Future<void> addTerritory(Territory territory) async {
    await _territoriesBoxInstance?.put(territory.id, territory);
  }

  Future<void> updateTerritory(Territory territory) async {
    await _territoriesBoxInstance?.put(territory.id, territory);
  }

  Future<void> deleteTerritory(String id) async {
    final houses = getHousesForTerritory(id);
    final photos = [
      ...?_territoriesBoxInstance?.get(id)?.photoPaths,
      for (final house in houses) ...house.photoPaths,
    ];
    for (final house in houses) {
      await _territoryHousesBoxInstance?.delete(house.id);
    }

    final territoryRecordIds = getTerritoryRecords(
      id,
    ).map((record) => record.id).toList();
    for (final recordId in territoryRecordIds) {
      await _territoryRecordsBoxInstance?.delete(recordId);
    }

    await _territoriesBoxInstance?.delete(id);
    PhotoStorage.delete(photos);
  }

  // User Settings
  UserSettings getUserSettings() {
    return _settingsBoxInstance?.get(_settingsKey) as UserSettings? ??
        UserSettings();
  }

  Future<void> saveUserSettings(UserSettings settings) async {
    await _settingsBoxInstance?.put(_settingsKey, settings);
  }

  // Monthly statistics. Applies the same 55-hour pioneer cap as
  // getHoursForMonth: DHD credit only counts up to a total of 55 hours,
  // and is dropped entirely when regular hours alone exceed 55.
  Map<String, double> getMonthlyHours() {
    final monthKeys = <String>{};
    for (final entry in getAllHourEntries()) {
      monthKeys.add(
        '${entry.date.year}-${entry.date.month.toString().padLeft(2, '0')}',
      );
    }

    final Map<String, double> monthlyHours = {};
    for (final key in monthKeys) {
      final monthDate = _parseMonthKey(key);
      if (monthDate == null) continue;
      monthlyHours[key] = getHoursForMonth(monthDate.year, monthDate.month);
    }
    return monthlyHours;
  }

  Map<String, int> getMonthlyReturnVisits() {
    final visits = getAllVisits().where((v) => v.isReturnVisit).toList();
    final Map<String, int> monthlyVisits = {};

    for (var visit in visits) {
      final key =
          '${visit.date.year}-${visit.date.month.toString().padLeft(2, '0')}';
      monthlyVisits[key] = (monthlyVisits[key] ?? 0) + 1;
    }

    return monthlyVisits;
  }

  Map<String, int> getMonthlyStudies() {
    return getMonthlyEffectiveStudies();
  }

  Set<String> getMonthlyReportMonthKeys() {
    final monthKeys = <String>{};
    monthKeys.addAll(getMonthlyHours().keys);
    monthKeys.addAll(getMonthlyEffectiveStudies().keys);
    monthKeys.addAll(getMonthlyManualNotes().keys);
    return monthKeys;
  }

  /// Изучения месяца: посещение создано в этом месяце или в нём есть запись.
  List<Visit> getAutoStudyVisitsForMonth(int year, int month) {
    bool inMonth(DateTime d) => d.year == year && d.month == month;
    final visitedIds = {
      for (final record in getAllVisitRecords())
        if (inMonth(record.date)) record.visitId,
    };
    return getAllVisits()
        .where((v) => v.isStudy && (inMonth(v.date) || visitedIds.contains(v.id)))
        .toList();
  }

  int getAutoStudiesForMonth(int year, int month) {
    return getAutoStudyVisitsForMonth(year, month).length;
  }

  bool hasManualStudiesOverrideForMonth(int year, int month) {
    final key = _monthKey(year, month);
    return _manualMonthlyStudiesBoxInstance?.containsKey(key) ?? false;
  }

  int getManualStudiesForMonth(int year, int month) {
    final key = _monthKey(year, month);
    return _manualMonthlyStudiesBoxInstance?.get(key, defaultValue: 0) ?? 0;
  }

  int getEffectiveStudiesForMonth(int year, int month) {
    if (hasManualStudiesOverrideForMonth(year, month)) {
      return getManualStudiesForMonth(year, month);
    }
    return getAutoStudiesForMonth(year, month);
  }

  Future<void> setManualStudiesForMonth(int year, int month, int value) async {
    if (value < 0) {
      throw ArgumentError('Manual studies value cannot be negative');
    }
    final key = _monthKey(year, month);
    await _manualMonthlyStudiesBoxInstance?.put(key, value);
  }

  Future<void> clearManualStudiesForMonth(int year, int month) async {
    final key = _monthKey(year, month);
    await _manualMonthlyStudiesBoxInstance?.delete(key);
  }

  Map<String, int> getMonthlyManualStudies() {
    final studies = <String, int>{};
    final box = _manualMonthlyStudiesBoxInstance;
    if (box == null) {
      return studies;
    }

    for (final entry in box.toMap().entries) {
      final key = entry.key.toString();
      studies[key] = entry.value;
    }
    return studies;
  }

  Map<String, int> getMonthlyAutoStudies() {
    final studies = <String, int>{};
    final recordDates = <String, List<DateTime>>{};
    for (final record in getAllVisitRecords()) {
      recordDates.putIfAbsent(record.visitId, () => []).add(record.date);
    }
    for (final visit in getAllVisits()) {
      if (!visit.isStudy) {
        continue;
      }
      final keys = {
        for (final date in [visit.date, ...?recordDates[visit.id]])
          _monthKey(date.year, date.month),
      };
      for (final key in keys) {
        studies[key] = (studies[key] ?? 0) + 1;
      }
    }
    return studies;
  }

  Map<String, int> getMonthlyEffectiveStudies() {
    final studies = getMonthlyAutoStudies();
    final manual = getMonthlyManualStudies();
    for (final entry in manual.entries) {
      studies[entry.key] = entry.value;
    }
    return studies;
  }

  /// Idempotent migration: any value still sitting in the legacy
  /// manual-monthly hours / DHD Hive boxes (`manual_monthly_hours` and
  /// `manual_monthly_hour_credit`) is folded into a HourEntry on the last
  /// day of that month, and the legacy entry is deleted. After this runs
  /// the boxes are empty and the rest of the codebase has a single source
  /// of truth: HourEntry. Safe to run on every start — when boxes are
  /// empty the loop is a no-op.
  Future<void> _runLegacyManualMonthlyMigration() async {
    final hoursBox = _manualMonthlyHoursBoxInstance;
    final creditBox = _manualMonthlyHourCreditBoxInstance;
    if (hoursBox == null && creditBox == null) return;

    final monthKeys = <String>{};
    if (hoursBox != null) {
      for (final key in hoursBox.keys) {
        if (key is String) monthKeys.add(key);
      }
    }
    if (creditBox != null) {
      for (final key in creditBox.keys) {
        if (key is String) monthKeys.add(key);
      }
    }
    if (monthKeys.isEmpty) return;

    for (final key in monthKeys) {
      final monthDate = _parseMonthKey(key);
      final hours = (hoursBox?.get(key) ?? 0.0).toDouble();
      final credit = (creditBox?.get(key) ?? 0.0).toDouble();

      if (monthDate != null && (hours > 0 || credit > 0)) {
        final lastDay = DateTime(monthDate.year, monthDate.month + 1, 0);
        await addHourEntry(
          HourEntry(date: lastDay, hours: hours, creditHours: credit),
        );
      }
      await hoursBox?.delete(key);
      await creditBox?.delete(key);
    }
  }

  String getManualNoteForMonth(int year, int month) {
    final key = _monthKey(year, month);
    return _manualMonthlyNotesBoxInstance?.get(key, defaultValue: '') ?? '';
  }

  Future<void> setManualNoteForMonth(int year, int month, String note) async {
    final key = _monthKey(year, month);
    final normalized = note.trim();
    if (normalized.isEmpty) {
      await _manualMonthlyNotesBoxInstance?.delete(key);
      return;
    }
    await _manualMonthlyNotesBoxInstance?.put(key, normalized);
  }

  Map<String, String> getMonthlyManualNotes() {
    final notes = <String, String>{};
    final box = _manualMonthlyNotesBoxInstance;
    if (box == null) {
      return notes;
    }

    for (final entry in box.toMap().entries) {
      final key = entry.key.toString();
      final value = entry.value.toString().trim();
      if (value.isNotEmpty) {
        notes[key] = value;
      }
    }
    return notes;
  }

  // Publications statistics for current month
  int getCurrentMonthVideo() {
    final now = DateTime.now();
    return getVideoForMonth(now.year, now.month);
  }

  int getVideoForMonth(int year, int month) {
    return getAllHourEntries()
        .where((e) => e.date.year == year && e.date.month == month)
        .fold(0, (sum, entry) => sum + entry.video);
  }

  int getCurrentMonthBooks() {
    final now = DateTime.now();
    return getBooksForMonth(now.year, now.month);
  }

  int getBooksForMonth(int year, int month) {
    return getAllHourEntries()
        .where((e) => e.date.year == year && e.date.month == month)
        .fold(0, (sum, entry) => sum + entry.books);
  }

  int getCurrentMonthJournals() {
    final now = DateTime.now();
    return getJournalsForMonth(now.year, now.month);
  }

  int getJournalsForMonth(int year, int month) {
    return getAllHourEntries()
        .where((e) => e.date.year == year && e.date.month == month)
        .fold(0, (sum, entry) => sum + entry.journals);
  }

  int getCurrentMonthBrochures() {
    final now = DateTime.now();
    return getBrochuresForMonth(now.year, now.month);
  }

  int getBrochuresForMonth(int year, int month) {
    return getAllHourEntries()
        .where((e) => e.date.year == year && e.date.month == month)
        .fold(0, (sum, entry) => sum + entry.brochures);
  }

  int getCurrentMonthBooklets() {
    final now = DateTime.now();
    return getBookletsForMonth(now.year, now.month);
  }

  int getBookletsForMonth(int year, int month) {
    return getAllHourEntries()
        .where((e) => e.date.year == year && e.date.month == month)
        .fold(0, (sum, entry) => sum + entry.booklets);
  }

  int getCurrentMonthInvitations() {
    final now = DateTime.now();
    return getInvitationsForMonth(now.year, now.month);
  }

  int getInvitationsForMonth(int year, int month) {
    return getAllHourEntries()
        .where((e) => e.date.year == year && e.date.month == month)
        .fold(0, (sum, entry) => sum + entry.invitations);
  }

  // Yearly publications statistics
  int getCurrentYearVideo() {
    final now = DateTime.now();
    return getVideoForYear(now.year);
  }

  int getVideoForYear(int year) {
    return getAllHourEntries()
        .where((e) => e.date.year == year)
        .fold(0, (sum, entry) => sum + entry.video);
  }

  int getCurrentYearBooks() {
    final now = DateTime.now();
    return getBooksForYear(now.year);
  }

  int getBooksForYear(int year) {
    return getAllHourEntries()
        .where((e) => e.date.year == year)
        .fold(0, (sum, entry) => sum + entry.books);
  }

  int getCurrentYearJournals() {
    final now = DateTime.now();
    return getJournalsForYear(now.year);
  }

  int getJournalsForYear(int year) {
    return getAllHourEntries()
        .where((e) => e.date.year == year)
        .fold(0, (sum, entry) => sum + entry.journals);
  }

  int getCurrentYearBrochures() {
    final now = DateTime.now();
    return getBrochuresForYear(now.year);
  }

  int getBrochuresForYear(int year) {
    return getAllHourEntries()
        .where((e) => e.date.year == year)
        .fold(0, (sum, entry) => sum + entry.brochures);
  }

  int getCurrentYearBooklets() {
    final now = DateTime.now();
    return getBookletsForYear(now.year);
  }

  int getBookletsForYear(int year) {
    return getAllHourEntries()
        .where((e) => e.date.year == year)
        .fold(0, (sum, entry) => sum + entry.booklets);
  }

  int getCurrentYearInvitations() {
    final now = DateTime.now();
    return getInvitationsForYear(now.year);
  }

  int getInvitationsForYear(int year) {
    return getAllHourEntries()
        .where((e) => e.date.year == year)
        .fold(0, (sum, entry) => sum + entry.invitations);
  }

  // Visit Records
  List<VisitRecord> getVisitRecords(String visitId) {
    return _visitRecordsBoxInstance?.values
            .where((record) => record.visitId == visitId)
            .toList() ??
        [];
  }

  List<VisitRecord> getAllVisitRecords() {
    return _visitRecordsBoxInstance?.values.toList() ?? [];
  }

  Future<void> addVisitRecord(VisitRecord record) async {
    await _visitRecordsBoxInstance?.put(record.id, record);
    visitRecordsRevision.value++;
  }

  Future<void> updateVisitRecord(VisitRecord record) async {
    await _visitRecordsBoxInstance?.put(record.id, record);
    visitRecordsRevision.value++;
  }

  Future<void> deleteVisitRecord(String id) async {
    await _visitRecordsBoxInstance?.delete(id);
    visitRecordsRevision.value++;
  }

  DateTime? getLastReturnVisitDate(String visitId) {
    final records = getVisitRecords(visitId);
    if (records.isEmpty) return null;
    records.sort((a, b) => b.date.compareTo(a.date));
    return records.first.date;
  }

  // Territory Houses
  List<TerritoryHouse> getHousesForTerritory(String territoryId) {
    return _territoryHousesBoxInstance?.values
            .where((house) => house.territoryId == territoryId)
            .toList() ??
        [];
  }

  List<TerritoryHouse> getTopLevelHousesForTerritory(String territoryId) {
    return _territoryHousesBoxInstance?.values
            .where(
              (house) =>
                  house.territoryId == territoryId &&
                  house.parentHouseId == null,
            )
            .toList() ??
        [];
  }

  List<TerritoryHouse> getApartmentsForHouse(String parentHouseId) {
    return _territoryHousesBoxInstance?.values
            .where((house) => house.parentHouseId == parentHouseId)
            .toList() ??
        [];
  }

  List<TerritoryHouse> getAllTerritoryHouses() {
    return _territoryHousesBoxInstance?.values.toList() ?? [];
  }

  /// Id строятся из времени и могут совпасть, а put молча затрёт чужой дом.
  void _ensureFreeHouseId(TerritoryHouse house, Set<String> taken) {
    final box = _territoryHousesBoxInstance;
    bool busy(String id) =>
        taken.contains(id) ||
        (box != null &&
            box.containsKey(id) &&
            !identical(box.get(id), house));
    var next = int.tryParse(house.id) ?? DateTime.now().millisecondsSinceEpoch;
    while (busy(house.id)) {
      house.id = (++next).toString();
    }
    taken.add(house.id);
  }

  Future<void> addTerritoryHouse(TerritoryHouse house) async {
    _ensureFreeHouseId(house, {});
    await _territoryHousesBoxInstance?.put(house.id, house);
  }

  Future<void> addTerritoryHousesBatch(Iterable<TerritoryHouse> houses) async {
    final box = _territoryHousesBoxInstance;
    if (box == null) return;
    final taken = <String>{};
    final list = houses.toList();
    for (final house in list) {
      _ensureFreeHouseId(house, taken);
    }
    await box.putAll({for (final h in list) h.id: h});
  }

  bool hasApartments(String houseId) =>
      getApartmentsForHouse(houseId).isNotEmpty;

  Future<void> updateTerritoryHouse(TerritoryHouse house) async {
    // Дом с квартирами не может стать квартирой: квартиры пропали бы из списка.
    if (house.unitType == HouseUnitType.apartment && hasApartments(house.id)) {
      house.unitType = HouseUnitType.house;
    }
    await _territoryHousesBoxInstance?.put(house.id, house);
  }

  /// «Участок 12, дом 14, кв. 5» по текущим данным; снимки из посещения —
  /// только если дом или участок удалены. null, если показать нечего.
  String? getVisitSourceLabel(Visit visit) {
    // Hive падает на ключе null, поэтому пустая строка.
    final house = _territoryHousesBoxInstance?.get(visit.houseId ?? '');
    final territory = _territoriesBoxInstance?.get(
      house?.territoryId ?? visit.territoryId ?? '',
    );
    final number =
        territory?.fieldNumber ?? visit.territoryFieldNumberSnapshot;

    // Метки свободные: «дом 14» не должен стать «дом дом 14».
    String named(String word, String label) =>
        RegExp('дом|кв', caseSensitive: false).hasMatch(label)
        ? label
        : '$word $label';

    final parent = _territoryHousesBoxInstance?.get(
      house?.parentHouseId ?? '',
    );
    final parts = [
      if (number != null) 'Участок $number',
      if (parent != null) named('дом', parent.label),
      if (house != null)
        named(
          house.parentHouseId != null ||
                  house.unitType == HouseUnitType.apartment
              ? 'кв.'
              : 'дом',
          house.label,
        )
      else
        ?visit.houseLabelSnapshot,
    ];
    return parts.isEmpty ? null : parts.join(', ');
  }

  /// Удаляет дом вместе с квартирами и их фото. Посещения остаются.
  Future<void> deleteTerritoryHouse(String id) async {
    final house = _territoryHousesBoxInstance?.get(id);
    final removed = [?house, ...getApartmentsForHouse(id)];
    for (final item in removed) {
      await _territoryHousesBoxInstance?.delete(item.id);
    }
    PhotoStorage.delete([for (final item in removed) ...item.photoPaths]);
  }

  // Territory Records
  List<TerritoryRecord> getTerritoryRecords(String territoryId) {
    return _territoryRecordsBoxInstance?.values
            .where((record) => record.territoryId == territoryId)
            .toList() ??
        [];
  }

  List<TerritoryRecord> getAllTerritoryRecords() {
    return _territoryRecordsBoxInstance?.values.toList() ?? [];
  }

  Future<void> addTerritoryRecord(TerritoryRecord record) async {
    await _territoryRecordsBoxInstance?.put(record.id, record);
  }

  Future<void> updateTerritoryRecord(TerritoryRecord record) async {
    await _territoryRecordsBoxInstance?.put(record.id, record);
  }

  Future<void> deleteTerritoryRecord(String id) async {
    await _territoryRecordsBoxInstance?.delete(id);
  }

  DateTime? getLastTerritoryRecordDate(String territoryId) {
    final records = getTerritoryRecords(territoryId);
    if (records.isEmpty) return null;
    records.sort((a, b) => b.date.compareTo(a.date));
    return records.first.date;
  }
}
