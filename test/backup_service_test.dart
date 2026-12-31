import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:e_stand_assistant/models/examination.dart';
import 'package:e_stand_assistant/models/hour_entry.dart';
import 'package:e_stand_assistant/models/territory.dart';
import 'package:e_stand_assistant/models/territory_house.dart';
import 'package:e_stand_assistant/models/territory_record.dart';
import 'package:e_stand_assistant/models/user_settings.dart';
import 'package:e_stand_assistant/models/visit.dart';
import 'package:e_stand_assistant/models/visit_record.dart';
import 'package:e_stand_assistant/services/backup_service.dart';
import 'package:e_stand_assistant/services/storage_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory dir;
  late StorageService storage;
  late BackupService backup;

  Future<void> open() async {
    storage = StorageService(hiveDirectoryPathOverride: dir.path);
    await storage.init();
    backup = BackupService(storage);
  }

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('backup_test_');
    await open();
  });

  tearDown(() async {
    await Hive.close();
    await dir.delete(recursive: true);
  });

  File photo(String name, List<int> bytes) =>
      File(p.join(dir.path, name))..writeAsBytesSync(bytes);

  String target() => p.join(dir.path, 'out', 'copy.zip');

  /// Всё содержимое базы: по нему сравниваются «до» и «после».
  Map<String, Object?> dump() {
    Object? plain(Object? v) => switch (v) {
      HourEntry e => [
        e.id, e.date, e.hours, e.examinationId, e.notes, e.video, e.books,
        e.journals, e.brochures, e.booklets, e.invitations, e.creditHours, //
      ],
      Visit e => [
        e.id, e.date, e.personName, e.notes, e.isReturnVisit, e.isStudy,
        e.houseId, e.territoryId, e.territoryFieldNumberSnapshot,
        e.houseLabelSnapshot, e.visitSource, e.phone, e.nextMeeting, //
      ],
      VisitRecord e => [e.id, e.date, e.visitId, e.notes],
      Territory e => [
        e.id, e.fieldNumber, e.postalCode, e.notes, e.photoPaths, //
      ],
      TerritoryRecord e => [e.id, e.date, e.territoryId, e.notes],
      TerritoryHouse e => [
        e.id, e.territoryId, e.unitType, e.label, e.notes, e.latitude,
        e.longitude, e.language, e.isHardRefusal, e.parentHouseId,
        e.photoPaths, e.notHomeAt, //
      ],
      Examination e => [e.id, e.date, e.hours, e.notes],
      _ => v,
    };
    Map<Object?, Object?> box<T>(String name) => {
      for (final e in Hive.box<T>(name).toMap().entries) e.key: plain(e.value),
    };
    final s = storage.getUserSettings();
    return {
      'hours': box<HourEntry>('hour_entries'),
      'visits': box<Visit>('visits'),
      'records': box<VisitRecord>('visit_records'),
      'territories': box<Territory>('territories'),
      'territoryRecords': box<TerritoryRecord>('territory_records'),
      'houses': box<TerritoryHouse>('territory_houses'),
      'examinations': box<Examination>('examinations'),
      'studies': box<int>('manual_monthly_studies'),
      'credit': box<double>('manual_monthly_hour_credit'),
      'manualHours': box<double>('manual_monthly_hours'),
      'notes': box<String>('manual_monthly_notes'),
      'settings': [
        s.serviceType, s.standWebsiteUrl, s.standUsername, s.standPassword,
        s.standSession, s.standDisplayName, s.standPendingVerifier,
        s.standPendingSince, //
      ],
      'timer': storage.timerStart,
    };
  }

  final date = DateTime(2026, 3, 4, 5, 6, 7, 8);

  /// Все поля всех моделей; вторые объекты — с пустыми.
  Future<void> fill() async {
    photo('t.jpg', [1, 2, 3]);
    photo('h.jpg', List.generate(3 * 1024 * 1024, (i) => i % 251));
    await storage.addHourEntry(
      HourEntry(
        id: 'h1',
        date: date,
        hours: 1.25,
        examinationId: 'x',
        notes: 'заметка',
        video: 1,
        books: 2,
        journals: 3,
        brochures: 4,
        booklets: 5,
        invitations: 6,
        creditHours: 0.5, //
      ),
    );
    await storage.addHourEntry(HourEntry(id: 'h2', date: date, hours: 0));
    await storage.addVisit(
      Visit(
        id: 'v1',
        date: date,
        personName: 'Анна',
        notes: 'n',
        isReturnVisit: true,
        isStudy: true,
        houseId: 'a1',
        territoryId: 't1',
        territoryFieldNumberSnapshot: '12',
        houseLabelSnapshot: '5',
        visitSource: VisitSource.house,
        phone: '+373',
        nextMeeting: date, //
      ),
    );
    await storage.addVisit(Visit(id: 'v2', date: date, personName: ''));
    await storage.addVisitRecord(
      VisitRecord(id: 'r1', date: date, visitId: 'v1', notes: 'разговор'),
    );
    await storage.addVisitRecord(
      VisitRecord(id: 'r2', date: date, visitId: 'v2'),
    );
    await storage.addTerritory(
      Territory(
        id: 't1',
        fieldNumber: '12',
        postalCode: '2001',
        notes: 'n',
        // Старые версии хранили полный путь.
        photoPaths: [p.join(dir.path, 't.jpg'), 'lost.jpg'], //
      ),
    );
    await storage.addTerritory(Territory(id: 't2', fieldNumber: '13'));
    await storage.addTerritoryRecord(
      TerritoryRecord(id: 'tr1', date: date, territoryId: 't1', notes: 'n'),
    );
    await storage.addTerritoryHouse(
      TerritoryHouse(
        id: 'a1',
        territoryId: 't1',
        unitType: HouseUnitType.apartment,
        label: '5',
        notes: 'n',
        latitude: 47.1,
        longitude: 28,
        language: HouseLanguage.en,
        isHardRefusal: true,
        parentHouseId: 'a2',
        photoPaths: ['h.jpg'],
        notHomeAt: date, //
      ),
    );
    await storage.addTerritoryHouse(
      TerritoryHouse(
        id: 'a2',
        territoryId: 't1',
        unitType: HouseUnitType.house,
        label: '1',
      ),
    );
    await storage.addExamination(
      Examination(id: 'e1', date: date, hours: 2, notes: 'n'),
    );
    await storage.addExamination(Examination(id: 'e2', date: date, hours: 1));
    await storage.setManualStudiesForMonth(2026, 3, 4);
    await storage.setManualNoteForMonth(2026, 3, 'примечание');
    await Hive.box<double>('manual_monthly_hour_credit').put('2026-03', 1.5);
    await Hive.box<double>('manual_monthly_hours').put('2026-03', 2);
    final settings = storage.getUserSettings()
      ..serviceType = ServiceType.specialPioneer
      ..standWebsiteUrl = 'https://stand.example'
      ..standUsername = 'user-secret'
      ..standPassword = 'password-secret'
      ..standSession = 'session-secret'
      ..standDisplayName = 'name-secret'
      ..standPendingVerifier = 'verifier-secret'
      ..standPendingSince = date;
    await storage.saveUserSettings(settings);
    await storage.setTimerStart(date);
  }

  /// Другие записи на телефоне, чтобы замена была видна.
  Future<void> change() async {
    await Hive.box<HourEntry>('hour_entries').clear();
    await storage.addHourEntry(HourEntry(id: 'new', date: date, hours: 9));
    await storage.addVisit(Visit(id: 'v1', date: date, personName: 'Другая'));
    await storage.setManualNoteForMonth(2027, 1, 'новое');
    final settings = storage.getUserSettings()
      ..serviceType = ServiceType.publisher
      ..standSession = 'other-session';
    await storage.saveUserSettings(settings);
    await storage.setTimerStart(null);
  }

  test('круг: все поля всех записей и фото', () async {
    await fill();
    final before = dump();
    final made = await backup.create(target());
    expect(made.photos, unorderedEquals(['t.jpg', 'h.jpg']));
    expect(made.missingPhotos, 1);
    File(p.join(dir.path, 'h.jpg')).deleteSync();
    photo('t.jpg', [9]); // то же имя, другое содержимое
    await change();

    await backup.restore(target());

    // Переживает перезапуск приложения.
    await Hive.close();
    final sessionBefore = 'other-session';
    await open();
    final after = dump();

    // Коробки старых ручных часов приложение при запуске переносит в записи.
    final hours = after['hours'] as Map;
    hours.removeWhere((k, _) => !(before['hours'] as Map).containsKey(k));
    for (final key in [
      'hours',
      'visits',
      'records',
      'territoryRecords',
      'examinations',
      'studies',
      'notes',
    ]) {
      expect(after[key], before[key], reason: key);
    }
    final house = (after['houses'] as Map)['a1'] as List;
    expect(house, (before['houses'] as Map)['a1']);
    expect(File(p.join(dir.path, 'h.jpg')).lengthSync(), 3 * 1024 * 1024);
    // Занятое имя не перезаписано, ссылка переведена на новое.
    expect(File(p.join(dir.path, 't.jpg')).readAsBytesSync(), [9]);
    final paths = storage
        .getAllTerritories()
        .singleWhere((t) => t.id == 't1')
        .photoPaths;
    expect(paths.last, 'lost.jpg');
    expect(File(p.join(dir.path, paths.first)).readAsBytesSync(), [1, 2, 3]);

    final settings = storage.getUserSettings();
    expect(settings.serviceType, ServiceType.specialPioneer);
    // Вход в стенд и таймер — те, что были на телефоне.
    expect(settings.standSession, sessionBefore);
    expect(settings.standPassword, 'password-secret');
    expect(storage.timerStart, isNull);
    expect(backup.safetyCopies(), hasLength(1));
  });

  test('в файле нет входа в стенд', () async {
    await fill();
    await backup.create(target());
    // Всё лежит без сжатия, поиска по байтам достаточно.
    final text = latin1.decode(File(target()).readAsBytesSync());
    expect(text, isNot(contains('secret')));
    expect(text, isNot(contains('stand.example')));
    expect(text, isNot(contains('timer')));
  });

  test('в копии есть каждое поле моделей', () async {
    await fill();
    await backup.create(target());
    final json = manifest(File(target()));
    // Первая запись числа полей в адаптере модели; перечисления так не пишут.
    int fields(String model) => int.parse(
      RegExp(r'\.\.writeByte\((\d+)\)\s*\.\.writeByte\(0\)')
          .firstMatch(File('lib/models/$model.g.dart').readAsStringSync())!
          .group(1)!,
    );
    for (final (key, model) in [
      ('hourEntries', 'hour_entry'),
      ('visits', 'visit'),
      ('visitRecords', 'visit_record'),
      ('territories', 'territory'),
      ('territoryRecords', 'territory_record'),
      ('examinations', 'examination'),
      ('houses', 'territory_house'),
    ]) {
      expect((json[key] as List).first, hasLength(fields(model)), reason: key);
    }
  });

  test('испорченные, чужие и новые файлы ничего не меняют', () async {
    await fill();
    await backup.create(target());
    final good = File(target()).readAsBytesSync();
    final json = manifest(File(target()));
    final photos = {
      't.jpg': [1, 2, 3],
      'h.jpg': List.generate(3 * 1024 * 1024, (i) => i % 251),
    };
    await change();
    final before = dump();

    Future<void> refused(List<int> bytes, [String part = 'повреждён']) async {
      final file = File(p.join(dir.path, 'bad.zip'))..writeAsBytesSync(bytes);
      await expectLater(
        backup.restore(file.path),
        throwsA(
          isA<BackupException>().having((e) => e.message, 'm', contains(part)),
        ),
      );
      expect(dump(), before);
    }

    await refused([]);
    await refused(utf8.encode('просто текст'));
    await refused(good.sublist(0, good.length ~/ 2));
    await refused(good.sublist(0, good.length - 10));
    await refused([...good]..[good.length ~/ 2] ^= 1); // бит внутри фото
    await refused(zip({'readme.txt': utf8.encode('x')}));
    await refused(zipJson({...json, 'format': 'other'}, photos));
    await refused(zipJson({...json, 'version': 2}, photos), 'новой версией');
    await refused(zipJson({...json}..remove('visits'), photos));
    await refused(zipJson({...json, 'serviceType': 'boss'}, photos));
    await refused(zipJson({...json, 'notes': []}, photos));
    final visit = (json['visits'] as List).first as Map;
    for (final broken in [
      {...visit, 'isStudy': 'yes'},
      {...visit, 'date': 'вчера'},
      {...visit, 'id': 'ключ'},
      {...visit}..remove('phone'),
    ]) {
      await refused(
        zipJson({
          ...json,
          'visits': [broken],
        }, photos),
      );
    }
    await refused(
      zipJson({
        ...json,
        'visits': [visit, visit],
      }, photos),
    );
    await refused(
      zipJson(json, {
        't.jpg': [1],
      }),
    ); // фото из списка нет
    expect(backup.safetyCopies(), isEmpty);
  });

  test('имена фото с путями отклоняются', () async {
    await fill();
    await backup.create(target());
    final json = manifest(File(target()));
    await change();
    final before = dump();
    for (final name in ['../evil.jpg', 'a/b.jpg', r'a\b.jpg', '..', '/etc/x']) {
      final territory = {
        ...(json['territories'] as List).first as Map,
        'photoPaths': [name],
      };
      for (final bytes in [
        zipJson(
          {
            ...json,
            'houses': [],
            'territories': [territory],
            'photos': [name],
          },
          {
            name: [1],
          },
        ),
        zipJson({
          ...json,
          'houses': [],
          'territories': [territory],
          'photos': [],
        }, {}),
      ]) {
        final file = File(p.join(dir.path, 'bad.zip'))..writeAsBytesSync(bytes);
        await expectLater(
          backup.restore(file.path),
          throwsA(isA<BackupException>()),
          reason: name,
        );
      }
    }
    expect(dump(), before);
    expect(File(p.join(dir.parent.path, 'evil.jpg')).existsSync(), isFalse);
  });

  test('сбой на любом шаге возвращает прежние записи', () async {
    await fill();
    await backup.create(target());
    File(p.join(dir.path, 'h.jpg')).deleteSync();
    await change();
    // Иначе при перезапуске приложение само перенесёт их в записи часов.
    await Hive.box<double>('manual_monthly_hour_credit').clear();
    await Hive.box<double>('manual_monthly_hours').clear();
    final before = dump();
    final files = dir.listSync().map((f) => f.path).toSet();

    for (var step = 0; step <= 11; step++) {
      final failing = BackupService(
        storage,
        onStep: (i) {
          if (i == step) throw const FileSystemException('диск полон');
        },
      );
      await expectLater(
        failing.restore(target()),
        throwsA(
          isA<BackupException>().having(
            (e) => e.message,
            'm',
            contains('Прежние записи сохранены'),
          ),
        ),
      );
      final now = dump();
      for (final key in before.keys) {
        expect(now[key], before[key], reason: 'шаг $step, $key');
      }
    }
    // Добавленные фото убраны.
    expect(dir.listSync().map((f) => f.path).toSet().difference(files), {
      p.join(dir.path, 'backups'),
    });
    await Hive.close();
    await open();
    expect(dump(), before);
  });

  test('большое, нечитаемое фото и NaN не срывают копию', () async {
    photo('ok.jpg', [1]);
    photo('big.jpg', []).openSync(mode: FileMode.append)
      ..truncateSync(50 * 1024 * 1024 + 1)
      ..closeSync();
    // Папка вместо файла не читается.
    Directory(p.join(dir.path, 'bad.jpg')).createSync();
    await storage.addTerritory(
      Territory(
        id: 't',
        fieldNumber: '1',
        photoPaths: ['ok.jpg', 'big.jpg', 'bad.jpg'],
      ),
    );
    await storage.addHourEntry(
      HourEntry(id: 'h', date: date, hours: double.nan, creditHours: 2),
    );
    await storage.addExamination(
      Examination(id: 'e', date: date, hours: double.infinity),
    );

    final made = await backup.create(target());
    expect(made.photos, ['ok.jpg']);
    expect(made.missingPhotos, 2);
    expect(made.damagedValues, 2);
    expect(made.hourEntries.single.hours, 0);
    expect(made.hourEntries.single.creditHours, 2);

    expect(await backup.restore(target()), 2);
    expect(File(p.join(dir.path, 'big.jpg')).existsSync(), isTrue);
  });

  test('«вернуть, что было» отменяет загрузку', () async {
    await fill();
    await backup.create(target());
    await change();
    final before = dump();
    await backup.restore(target());
    await backup.restore(backup.safetyCopies().first.path);
    final after = dump();
    for (final key in ['hours', 'visits', 'records', 'houses', 'notes']) {
      expect(after[key], before[key], reason: key);
    }
  });
}

Map<String, dynamic> manifest(File file) =>
    jsonDecode(
          utf8.decode(
            ZipDecoder()
                    .decodeBytes(file.readAsBytesSync())
                    .findFile('backup.json')!
                    .content
                as List<int>,
          ),
        )
        as Map<String, dynamic>;

List<int> zip(Map<String, List<int>> files) {
  final archive = Archive();
  for (final e in files.entries) {
    final bytes = Uint8List.fromList(e.value);
    archive.addFile(ArchiveFile(e.key, bytes.length, bytes)..compress = false);
  }
  return ZipEncoder().encode(archive)!;
}

List<int> zipJson(Map<String, dynamic> json, Map<String, List<int>> photos) =>
    zip({
      'backup.json': utf8.encode(jsonEncode(json)),
      for (final e in photos.entries) 'photos/${e.key}': e.value,
    });
