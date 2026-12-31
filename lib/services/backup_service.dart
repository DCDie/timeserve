import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive_io.dart';
import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';
import 'package:path/path.dart' as p;

import '../models/examination.dart';
import '../models/hour_entry.dart';
import '../models/territory.dart';
import '../models/territory_house.dart';
import '../models/territory_record.dart';
import '../models/user_settings.dart';
import '../models/visit.dart';
import '../models/visit_record.dart';
import '../utils/photo_storage.dart';
import 'storage_service.dart';

/// [message] показывается пользователю как есть.
class BackupException implements Exception {
  final String message;
  const BackupException(this.message);

  @override
  String toString() => message;
}

const _format = 'timeserve-backup';
const _version = 1;
const _manifestName = 'backup.json';
const _photoPrefix = 'photos/';
const _maxFileBytes = 2 * 1024 * 1024 * 1024;
const _maxManifestBytes = 20 * 1024 * 1024;
const _maxPhotoBytes = 50 * 1024 * 1024;
const _maxEntries = 20000;

const _damaged = BackupException(
  'Файл повреждён или это не копия TimeServe. Записи не изменены.',
);
const _newer = BackupException(
  'Эта копия сделана более новой версией приложения. '
  'Обновите TimeServe и загрузите её снова. Записи не изменены.',
);

/// Содержимое копии. Вход в стенд и идущий таймер сюда не входят.
class BackupData {
  final DateTime createdAt;
  final ServiceType serviceType;
  final List<HourEntry> hourEntries;
  final List<Visit> visits;
  final List<VisitRecord> visitRecords;
  final List<Territory> territories;
  final List<TerritoryRecord> territoryRecords;
  final List<TerritoryHouse> houses;
  final List<Examination> examinations;
  final Map<String, int> manualStudies;
  final Map<String, double> manualHourCredit;
  final Map<String, double> manualHours;
  final Map<String, String> notes;

  /// Имена фото, чьи файлы лежат в копии.
  final List<String> photos;

  /// Сколько нечисловых часов и координат не удалось перенести как есть.
  final int damagedValues;

  BackupData({
    required this.createdAt,
    required this.serviceType,
    required this.hourEntries,
    required this.visits,
    required this.visitRecords,
    required this.territories,
    required this.territoryRecords,
    required this.houses,
    required this.examinations,
    required this.manualStudies,
    required this.manualHourCredit,
    required this.manualHours,
    required this.notes,
    required this.photos,
    required this.damagedValues,
  });

  /// Фото, на которые ссылаются записи, но файла в копии нет.
  int get missingPhotos {
    final referenced = {
      for (final t in territories) ...t.photoPaths,
      for (final h in houses) ...h.photoPaths,
    };
    return referenced.difference(photos.toSet()).length;
  }
}

class BackupService {
  final StorageService storage;

  /// Вызывается перед записью каждой коробки: тесты так обрывают замену.
  @visibleForTesting
  final void Function(int step)? onStep;

  BackupService(this.storage, {this.onStep});

  static String get _documents => PhotoStorage.resolve('_').parent.path;

  static Directory get _safetyDirectory =>
      Directory(p.join(_documents, 'backups'));

  /// Копии, снятые перед заменой записей; новые первыми.
  List<File> safetyCopies() {
    final dir = _safetyDirectory;
    if (!dir.existsSync()) return [];
    return dir
        .listSync()
        .whereType<File>()
        .where((f) => p.basename(f.path).startsWith('before_restore_'))
        .toList()
      ..sort((a, b) => b.path.compareTo(a.path));
  }

  /// Пишет копию и сразу читает обратно: копия, которую нельзя загрузить,
  /// хуже, чем ошибка сейчас.
  Future<BackupData> create(String target) async {
    final sources = <String, String>{}; // имя в копии -> файл на телефоне
    String exportName(String stored) {
      final file = PhotoStorage.resolve(stored);
      final base = p.basename(stored).replaceAll('\\', '_');
      var name = base;
      for (var i = 2; (sources[name] ?? file.path) != file.path; i++) {
        name = '${i}_$base';
      }
      sources[name] = file.path;
      return name;
    }

    List<String> names(List<String> stored) => [
      for (final value in stored)
        if (value.isNotEmpty) exportName(value),
    ];

    final territories = [
      for (final t in storage.getAllTerritories())
        _territoryToJson(t, names(t.photoPaths)),
    ];
    final houseItems = storage.getAllTerritoryHouses();
    final housePhotos = [for (final h in houseItems) names(h.photoPaths)];
    // NaN и бесконечность в JSON не записать: часы становятся 0, координата
    // пустой, а пользователю называют число таких значений.
    var damaged = 0;
    Map<String, Object?> finite(
      Map<String, Object?> json, [
      Object? replacement = 0.0,
    ]) {
      for (final key in json.keys.toList()) {
        final value = json[key];
        if (value is double && !value.isFinite) {
          json[key] = replacement;
          damaged++;
        }
      }
      return json;
    }

    final manifest = <String, Object?>{
      'format': _format,
      'version': _version,
      'createdAt': DateTime.now().toIso8601String(),
      'serviceType': storage.getUserSettings().serviceType.name,
      'hourEntries': [
        for (final e in storage.getAllHourEntries()) finite(_hourToJson(e)),
      ],
      'visits': storage.getAllVisits().map(_visitToJson).toList(),
      'visitRecords': storage
          .getAllVisitRecords()
          .map(_visitRecordToJson)
          .toList(),
      'territories': territories,
      'territoryRecords': storage
          .getAllTerritoryRecords()
          .map(_territoryRecordToJson)
          .toList(),
      'houses': [
        for (var i = 0; i < houseItems.length; i++)
          finite(_houseToJson(houseItems[i], housePhotos[i]), null),
      ],
      'examinations': [
        for (final e in storage.getAllExaminations())
          finite(_examinationToJson(e)),
      ],
      'manualStudies': _boxMap<int>('manual_monthly_studies'),
      'manualHourCredit': finite(_boxMap<double>('manual_monthly_hour_credit')),
      'manualHours': finite(_boxMap<double>('manual_monthly_hours')),
      'notes': _boxMap<String>('manual_monthly_notes'),
    };
    manifest['damagedValues'] = damaged;

    try {
      await Directory(p.dirname(target)).create(recursive: true);
      await _runWrite(target, manifest, sources);
      if (File(target).lengthSync() > _maxFileBytes) {
        throw const BackupException(
          'Фото слишком много для одной копии: она получается больше 2 ГБ.',
        );
      }
      return await inspect(target);
    } catch (e) {
      debugPrint('Backup failed: $e');
      final file = File(target);
      if (file.existsSync()) file.deleteSync();
      if (e is BackupException && !identical(e.message, _damaged.message)) {
        rethrow;
      }
      throw BackupException(
        e is FileSystemException
            ? 'Не удалось создать копию. Проверьте, есть ли свободное место.'
            : 'Не удалось создать копию. Записи на телефоне не изменены.',
      );
    }
  }

  static Map<String, T> _boxMap<T>(String name) => {
    for (final e in Hive.box<T>(name).toMap().entries) '${e.key}': e.value,
  };

  // Отдельные функции, чтобы в изолят не попало ничего лишнего.
  static Future<void> _runWrite(
    String target,
    Map<String, Object?> manifest,
    Map<String, String> photos,
  ) => Isolate.run(() => _writeZip(target, manifest, photos));

  static Future<BackupData> _runRead(String path) =>
      Isolate.run(() => _readZip(path));

  static Future<(Map<String, String>, List<String>)> _runExtract(
    String path,
    String directory,
    List<String> names,
  ) => Isolate.run(() => _extract(path, directory, names));

  /// Проверяет файл целиком, ничего не меняя.
  Future<BackupData> inspect(String path) async {
    try {
      return await _runRead(path);
    } on BackupException {
      rethrow;
    } catch (e) {
      debugPrint('Backup read failed: $e');
      throw _damaged;
    }
  }

  /// Заменяет записи на телефоне содержимым копии. Либо целиком, либо никак.
  /// Возвращает, сколько повреждённых значений в копии прежних записей.
  Future<int> restore(String path) async {
    final data = await inspect(path);

    final stamp = DateTime.now().millisecondsSinceEpoch;
    final BackupData safety;
    try {
      safety = await create(
        p.join(_safetyDirectory.path, 'before_restore_$stamp.zip'),
      );
    } on BackupException {
      throw const BackupException(
        'Не удалось сохранить копию нынешних записей, поэтому ничего не '
        'заменено. Проверьте свободное место.',
      );
    }

    // Фото кладутся новыми файлами, старые не перезаписываются: откату
    // достаточно удалить добавленное.
    final Map<String, String> renamed;
    final List<String> added;
    try {
      (renamed, added) = await _runExtract(path, _documents, data.photos);
    } catch (e) {
      debugPrint('Backup photos failed: $e');
      throw const BackupException(
        'Не удалось сохранить фото из копии. Проверьте свободное место. '
        'Записи не изменены.',
      );
    }
    for (final list in [
      for (final t in data.territories) t.photoPaths,
      for (final h in data.houses) h.photoPaths,
    ]) {
      for (var i = 0; i < list.length; i++) {
        list[i] = renamed[list[i]] ?? list[i];
      }
    }

    Map<String, T> byId<T>(List<T> items, String Function(T) id) => {
      for (final item in items) id(item): item,
    };
    final swaps = <_Swap<Object?>>[
      _Swap<HourEntry>('hour_entries', byId(data.hourEntries, (e) => e.id)),
      _Swap<Visit>('visits', byId(data.visits, (e) => e.id)),
      _Swap<VisitRecord>('visit_records', byId(data.visitRecords, (e) => e.id)),
      _Swap<Territory>('territories', byId(data.territories, (e) => e.id)),
      _Swap<TerritoryRecord>(
        'territory_records',
        byId(data.territoryRecords, (e) => e.id),
      ),
      _Swap<TerritoryHouse>('territory_houses', byId(data.houses, (e) => e.id)),
      _Swap<Examination>('examinations', byId(data.examinations, (e) => e.id)),
      _Swap<int>('manual_monthly_studies', data.manualStudies),
      _Swap<double>('manual_monthly_hour_credit', data.manualHourCredit),
      _Swap<double>('manual_monthly_hours', data.manualHours),
      _Swap<String>('manual_monthly_notes', data.notes),
    ];
    // Объект настроек тот же, что держит SettingsProvider: вход в стенд
    // остаётся как был.
    final settings = storage.getUserSettings();
    final oldType = settings.serviceType;
    try {
      for (var i = 0; i < swaps.length; i++) {
        onStep?.call(i);
        await swaps[i].apply();
      }
      onStep?.call(swaps.length);
      settings.serviceType = data.serviceType;
      await storage.saveUserSettings(settings);
    } catch (e) {
      debugPrint('Backup restore failed, rolling back: $e');
      var rolledBack = true;
      for (final swap in swaps) {
        try {
          await swap.rollback();
        } catch (e) {
          debugPrint('Rollback failed: $e');
          rolledBack = false;
        }
      }
      try {
        settings.serviceType = oldType;
        await storage.saveUserSettings(settings);
      } catch (e) {
        debugPrint('Rollback failed: $e');
        rolledBack = false;
      }
      // Неудавшийся откат: добавленные фото могут быть уже нужны записям.
      if (rolledBack) PhotoStorage.delete(added);
      storage.visitRecordsRevision.value++;
      throw BackupException(
        rolledBack
            ? 'Не удалось загрузить копию. Прежние записи сохранены.'
            : 'Не удалось загрузить копию. Нажмите «Вернуть записи, что были '
                  'до загрузки».',
      );
    }
    storage.visitRecordsRevision.value++;
    for (final old in safetyCopies().skip(2)) {
      try {
        old.deleteSync();
      } catch (_) {
        // Лишняя копия не мешает.
      }
    }
    return safety.damagedValues;
  }
}

/// Замена содержимого одной коробки с возможностью вернуть прежнее.
class _Swap<T> {
  final Box<T> box;
  final Map<String, T> next;
  final Map<dynamic, T> previous;

  _Swap(String name, this.next)
    : box = Hive.box<T>(name),
      previous = Map<dynamic, T>.of(Hive.box<T>(name).toMap());

  Future<void> apply() => _write(next);

  Future<void> rollback() => _write(previous);

  // Сначала запись, потом удаление лишнего: если приложение закроют посреди,
  // коробка не останется пустой.
  Future<void> _write(Map<dynamic, T> values) async {
    await box.putAll(values);
    await box.deleteAll(box.keys.where((k) => !values.containsKey(k)).toList());
  }
}

// --- zip ---

Future<void> _writeZip(
  String target,
  Map<String, Object?> manifest,
  Map<String, String> photos,
) async {
  final encoder = ZipFileEncoder()..create(target);
  // Всё без сжатия: фото уже сжаты, а чтение не требует распаковки.
  void add(String name, List<int> bytes) =>
      encoder.addArchiveFile(ArchiveFile.noCompress(name, bytes.length, bytes));
  final written = <String>[];
  for (final photo in photos.entries) {
    final Uint8List bytes;
    // Пропавшее, нечитаемое или слишком большое фото не срывает копию: оно
    // считается недостающим. В памяти всегда только одно.
    try {
      final file = File(photo.value);
      if (file.lengthSync() > _maxPhotoBytes) continue;
      bytes = file.readAsBytesSync();
    } on FileSystemException {
      continue;
    }
    add('$_photoPrefix${photo.key}', bytes);
    written.add(photo.key);
  }
  // Последним: в нём только те фото, что действительно легли в файл.
  add(_manifestName, utf8.encode(jsonEncode({...manifest, 'photos': written})));
  await encoder.close();
}

T _withZip<T>(String path, T Function(Map<String, ZipFileHeader>) body) {
  final length = File(path).lengthSync();
  if (length < 22 || length > _maxFileBytes) throw _damaged;
  // Наша копия кончается записью конца zip без комментария. Без этой проверки
  // ZipDirectory на обрезанном файле часами ищет её с конца по байту.
  final file = File(path).openSync();
  try {
    file.setPositionSync(length - 22);
    if (file.readSync(4).join(',') != '80,75,5,6') throw _damaged;
  } finally {
    file.closeSync();
  }
  final input = InputFileStream(path);
  try {
    if (input.peekBytes(4).toUint8List().join(',') != '80,75,3,4') {
      throw _damaged;
    }
    final headers = ZipDirectory.read(input).fileHeaders;
    if (headers.length > _maxEntries) throw _damaged;
    final entries = {for (final h in headers) h.filename: h};
    if (entries.length != headers.length) throw _damaged;
    return body(entries);
  } finally {
    input.closeSync();
  }
}

Uint8List _entryBytes(ZipFileHeader header, int limit) {
  final file = header.file!;
  if (file.compressionMethod != ZipFile.zipCompressionStore ||
      header.uncompressedSize! > limit) {
    throw _damaged;
  }
  final bytes = (file.rawContent as InputStreamBase).toUint8List();
  if (bytes.length != header.uncompressedSize ||
      getCrc32(bytes) != header.crc32) {
    throw _damaged;
  }
  return bytes;
}

bool _isPhotoName(String name) =>
    name.isNotEmpty &&
    name != '.' &&
    name != '..' &&
    !name.contains(RegExp(r'[/\\\x00]')) &&
    utf8.encode(name).length <= 255;

BackupData _readZip(String path) => _withZip(path, (entries) {
  final manifest = entries[_manifestName];
  if (manifest == null) throw _damaged;
  final json = jsonDecode(
    utf8.decode(_entryBytes(manifest, _maxManifestBytes)),
  );
  if (json is! Map<String, dynamic> || json['format'] != _format) {
    throw _damaged;
  }
  final version = json['version'];
  if (version is! int || version < 1) throw _damaged;
  if (version > _version) throw _newer;

  final data = _parse(json);
  if (data.photos.toSet().length != data.photos.length ||
      !data.photos.every(_isPhotoName)) {
    throw _damaged;
  }
  final expected = {
    _manifestName,
    for (final n in data.photos) '$_photoPrefix$n',
  };
  if (entries.length != expected.length ||
      !entries.keys.every(expected.contains)) {
    throw _damaged;
  }
  for (final name in data.photos) {
    _entryBytes(entries['$_photoPrefix$name']!, _maxPhotoBytes);
  }
  return data;
});

/// Возвращает переименования (имя в копии -> имя на телефоне) и добавленное.
(Map<String, String>, List<String>) _extract(
  String path,
  String directory,
  List<String> names,
) => _withZip(path, (entries) {
  final renamed = <String, String>{};
  final added = <String>[];
  final stamp = DateTime.now().millisecondsSinceEpoch;
  try {
    for (var i = 0; i < names.length; i++) {
      final name = names[i];
      final bytes = _entryBytes(entries['$_photoPrefix$name']!, _maxPhotoBytes);
      var file = File(p.join(directory, name));
      if (file.existsSync()) {
        if (file.lengthSync() == bytes.length &&
            getCrc32(file.readAsBytesSync()) == getCrc32(bytes)) {
          continue;
        }
        final extension = p.extension(name);
        final other =
            'restored_${stamp}_$i'
            '${extension.length <= 6 ? extension : ''}';
        renamed[name] = other;
        file = File(p.join(directory, other));
      }
      added.add(file.path);
      file.writeAsBytesSync(bytes, flush: true);
    }
  } catch (_) {
    for (final file in added) {
      if (File(file).existsSync()) File(file).deleteSync();
    }
    rethrow;
  }
  return (renamed, [for (final file in added) p.basename(file)]);
});

// --- JSON ---

Map<String, Object?> _hourToJson(HourEntry e) => {
  'id': e.id,
  'date': e.date.toIso8601String(),
  'hours': e.hours,
  'examinationId': e.examinationId,
  'notes': e.notes,
  'video': e.video,
  'books': e.books,
  'journals': e.journals,
  'brochures': e.brochures,
  'booklets': e.booklets,
  'invitations': e.invitations,
  'creditHours': e.creditHours,
};

Map<String, Object?> _visitToJson(Visit v) => {
  'id': v.id,
  'date': v.date.toIso8601String(),
  'personName': v.personName,
  'notes': v.notes,
  'isReturnVisit': v.isReturnVisit,
  'isStudy': v.isStudy,
  'houseId': v.houseId,
  'territoryId': v.territoryId,
  'territoryFieldNumberSnapshot': v.territoryFieldNumberSnapshot,
  'houseLabelSnapshot': v.houseLabelSnapshot,
  'visitSource': v.visitSource?.name,
  'phone': v.phone,
  'nextMeeting': v.nextMeeting?.toIso8601String(),
};

Map<String, Object?> _visitRecordToJson(VisitRecord r) => {
  'id': r.id,
  'date': r.date.toIso8601String(),
  'visitId': r.visitId,
  'notes': r.notes,
};

Map<String, Object?> _territoryToJson(Territory t, List<String> photos) => {
  'id': t.id,
  'fieldNumber': t.fieldNumber,
  'postalCode': t.postalCode,
  'notes': t.notes,
  'photoPaths': photos,
};

Map<String, Object?> _territoryRecordToJson(TerritoryRecord r) => {
  'id': r.id,
  'date': r.date.toIso8601String(),
  'territoryId': r.territoryId,
  'notes': r.notes,
};

Map<String, Object?> _houseToJson(TerritoryHouse h, List<String> photos) => {
  'id': h.id,
  'territoryId': h.territoryId,
  'unitType': h.unitType.name,
  'label': h.label,
  'notes': h.notes,
  'latitude': h.latitude,
  'longitude': h.longitude,
  'language': h.language.name,
  'isHardRefusal': h.isHardRefusal,
  'parentHouseId': h.parentHouseId,
  'photoPaths': photos,
  'notHomeAt': h.notHomeAt?.toIso8601String(),
};

Map<String, Object?> _examinationToJson(Examination e) => {
  'id': e.id,
  'date': e.date.toIso8601String(),
  'hours': e.hours,
  'notes': e.notes,
};

/// Отсутствующее поле или чужой тип — повреждённый файл.
T _get<T>(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (!json.containsKey(key) || value is! T) throw _damaged;
  return value;
}

/// Идентификатор годится в ключ Hive: ASCII не длиннее 255.
String _key(String value) {
  if (value.isEmpty ||
      value.length > 255 ||
      value.codeUnits.any((c) => c > 127)) {
    throw _damaged;
  }
  return value;
}

double _double(num value) {
  final result = value.toDouble();
  if (!result.isFinite) throw _damaged;
  return result;
}

DateTime _date(Map<String, dynamic> json, String key) =>
    DateTime.parse(_get<String>(json, key));

DateTime? _optionalDate(Map<String, dynamic> json, String key) {
  final value = _get<String?>(json, key);
  return value == null ? null : DateTime.parse(value);
}

List<String> _strings(Map<String, dynamic> json, String key) => [
  for (final value in _get<List<dynamic>>(json, key))
    value is String ? value : throw _damaged,
];

List<String> _photoList(Map<String, dynamic> json) {
  final names = _strings(json, 'photoPaths');
  if (!names.every(_isPhotoName)) throw _damaged;
  return names;
}

List<T> _list<T>(
  Map<String, dynamic> json,
  String key,
  T Function(Map<String, dynamic> item, String id) build,
) {
  final ids = <String>{};
  return [
    for (final item in _get<List<dynamic>>(json, key))
      if (item is Map<String, dynamic> && ids.add(_get<String>(item, 'id')))
        build(item, _key(item['id'] as String))
      else
        throw _damaged,
  ];
}

Map<String, T> _map<S, T>(
  Map<String, dynamic> json,
  String key,
  T Function(S value) convert,
) => {
  for (final e in _get<Map<String, dynamic>>(json, key).entries)
    _key(e.key): e.value is S ? convert(e.value as S) : throw _damaged,
};

BackupData _parse(Map<String, dynamic> json) => BackupData(
  createdAt: _date(json, 'createdAt'),
  serviceType: ServiceType.values.byName(_get<String>(json, 'serviceType')),
  hourEntries: _list(
    json,
    'hourEntries',
    (j, id) => HourEntry(
      id: id,
      date: _date(j, 'date'),
      hours: _double(_get<num>(j, 'hours')),
      examinationId: _get<String?>(j, 'examinationId'),
      notes: _get<String?>(j, 'notes'),
      video: _get<int>(j, 'video'),
      books: _get<int>(j, 'books'),
      journals: _get<int>(j, 'journals'),
      brochures: _get<int>(j, 'brochures'),
      booklets: _get<int>(j, 'booklets'),
      invitations: _get<int>(j, 'invitations'),
      creditHours: _double(_get<num>(j, 'creditHours')),
    ),
  ),
  visits: _list(json, 'visits', (j, id) {
    final source = _get<String?>(j, 'visitSource');
    return Visit(
      id: id,
      date: _date(j, 'date'),
      personName: _get<String>(j, 'personName'),
      notes: _get<String?>(j, 'notes'),
      isReturnVisit: _get<bool>(j, 'isReturnVisit'),
      isStudy: _get<bool>(j, 'isStudy'),
      houseId: _get<String?>(j, 'houseId'),
      territoryId: _get<String?>(j, 'territoryId'),
      territoryFieldNumberSnapshot: _get<String?>(
        j,
        'territoryFieldNumberSnapshot',
      ),
      houseLabelSnapshot: _get<String?>(j, 'houseLabelSnapshot'),
      visitSource: source == null ? null : VisitSource.values.byName(source),
      phone: _get<String?>(j, 'phone'),
      nextMeeting: _optionalDate(j, 'nextMeeting'),
    );
  }),
  visitRecords: _list(
    json,
    'visitRecords',
    (j, id) => VisitRecord(
      id: id,
      date: _date(j, 'date'),
      visitId: _get<String>(j, 'visitId'),
      notes: _get<String?>(j, 'notes'),
    ),
  ),
  territories: _list(
    json,
    'territories',
    (j, id) => Territory(
      id: id,
      fieldNumber: _get<String>(j, 'fieldNumber'),
      postalCode: _get<String?>(j, 'postalCode'),
      notes: _get<String?>(j, 'notes'),
      photoPaths: _photoList(j),
    ),
  ),
  territoryRecords: _list(
    json,
    'territoryRecords',
    (j, id) => TerritoryRecord(
      id: id,
      date: _date(j, 'date'),
      territoryId: _get<String>(j, 'territoryId'),
      notes: _get<String?>(j, 'notes'),
    ),
  ),
  houses: _list(json, 'houses', (j, id) {
    final latitude = _get<num?>(j, 'latitude');
    final longitude = _get<num?>(j, 'longitude');
    return TerritoryHouse(
      id: id,
      territoryId: _get<String>(j, 'territoryId'),
      unitType: HouseUnitType.values.byName(_get<String>(j, 'unitType')),
      label: _get<String>(j, 'label'),
      notes: _get<String?>(j, 'notes'),
      latitude: latitude == null ? null : _double(latitude),
      longitude: longitude == null ? null : _double(longitude),
      language: HouseLanguage.values.byName(_get<String>(j, 'language')),
      isHardRefusal: _get<bool>(j, 'isHardRefusal'),
      parentHouseId: _get<String?>(j, 'parentHouseId'),
      photoPaths: _photoList(j),
      notHomeAt: _optionalDate(j, 'notHomeAt'),
    );
  }),
  examinations: _list(
    json,
    'examinations',
    (j, id) => Examination(
      id: id,
      date: _date(j, 'date'),
      hours: _double(_get<num>(j, 'hours')),
      notes: _get<String?>(j, 'notes'),
    ),
  ),
  manualStudies: _map<int, int>(json, 'manualStudies', (v) => v),
  manualHourCredit: _map<num, double>(json, 'manualHourCredit', _double),
  manualHours: _map<num, double>(json, 'manualHours', _double),
  notes: _map<String, String>(json, 'notes', (v) => v),
  photos: _strings(json, 'photos'),
  damagedValues: _get<int>(json, 'damagedValues'),
);
