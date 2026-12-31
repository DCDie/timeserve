import 'dart:io';

import 'package:e_stand_assistant/models/territory_house.dart';
import 'package:e_stand_assistant/models/user_settings.dart';
import 'package:e_stand_assistant/models/visit.dart';
import 'package:e_stand_assistant/services/storage_service.dart';
import 'package:e_stand_assistant/utils/app_accent.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:hive/src/hive_impl.dart';

class _OldVisit {
  final DateTime date;
  final String personName;
  final String? notes;
  final bool isReturnVisit;
  final bool isStudy;
  final String id;

  const _OldVisit({
    required this.date,
    required this.personName,
    this.notes,
    required this.isReturnVisit,
    required this.isStudy,
    required this.id,
  });
}

class _OldVisitAdapter extends TypeAdapter<_OldVisit> {
  @override
  final int typeId = 7;

  @override
  _OldVisit read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (var i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return _OldVisit(
      date: fields[0] as DateTime,
      personName: fields[1] as String,
      notes: fields[2] as String?,
      isReturnVisit: fields[3] as bool,
      isStudy: fields[4] as bool,
      id: fields[5] as String,
    );
  }

  @override
  void write(BinaryWriter writer, _OldVisit obj) {
    writer
      ..writeByte(6)
      ..writeByte(0)
      ..write(obj.date)
      ..writeByte(1)
      ..write(obj.personName)
      ..writeByte(2)
      ..write(obj.notes)
      ..writeByte(3)
      ..write(obj.isReturnVisit)
      ..writeByte(4)
      ..write(obj.isStudy)
      ..writeByte(5)
      ..write(obj.id);
  }
}

enum _OldServiceType {
  publisher,
  auxiliaryPioneer,
  regularPioneer,
  specialPioneer,
}

class _OldServiceTypeAdapter extends TypeAdapter<_OldServiceType> {
  @override
  final int typeId = 4;

  @override
  _OldServiceType read(BinaryReader reader) {
    switch (reader.readByte()) {
      case 0:
        return _OldServiceType.publisher;
      case 1:
        return _OldServiceType.auxiliaryPioneer;
      case 2:
        return _OldServiceType.regularPioneer;
      case 3:
        return _OldServiceType.specialPioneer;
      default:
        return _OldServiceType.publisher;
    }
  }

  @override
  void write(BinaryWriter writer, _OldServiceType obj) {
    switch (obj) {
      case _OldServiceType.publisher:
        writer.writeByte(0);
        break;
      case _OldServiceType.auxiliaryPioneer:
        writer.writeByte(1);
        break;
      case _OldServiceType.regularPioneer:
        writer.writeByte(2);
        break;
      case _OldServiceType.specialPioneer:
        writer.writeByte(3);
        break;
    }
  }
}

class _OldUserSettings {
  final _OldServiceType serviceType;

  const _OldUserSettings({required this.serviceType});
}

class _OldUserSettingsAdapter extends TypeAdapter<_OldUserSettings> {
  @override
  final int typeId = 5;

  @override
  _OldUserSettings read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (var i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return _OldUserSettings(serviceType: fields[0] as _OldServiceType);
  }

  @override
  void write(BinaryWriter writer, _OldUserSettings obj) {
    writer
      ..writeByte(1)
      ..writeByte(0)
      ..write(obj.serviceType);
  }
}

class _SettingsBeforeAccent {}

// Пишет настройки так, как до появления accentColor: поля 0..7.
class _SettingsBeforeAccentAdapter extends TypeAdapter<_SettingsBeforeAccent> {
  @override
  final int typeId = 5;

  @override
  _SettingsBeforeAccent read(BinaryReader reader) => throw UnimplementedError();

  @override
  void write(BinaryWriter writer, _SettingsBeforeAccent obj) {
    final fields = <Object?>[
      ServiceType.regularPioneer,
      'https://stand.example',
      'user',
      'secret',
      'session',
      'Имя',
      'verifier',
      DateTime(2026, 2, 3, 4, 5),
    ];
    writer.writeByte(fields.length);
    for (var i = 0; i < fields.length; i++) {
      writer
        ..writeByte(i)
        ..write(fields[i]);
    }
  }
}

class _OldHouse {}

// Пишет дом так, как до появления notHomeAt: поля 0..10.
class _OldHouseAdapter extends TypeAdapter<_OldHouse> {
  @override
  final int typeId = 13;

  @override
  _OldHouse read(BinaryReader reader) => throw UnimplementedError();

  @override
  void write(BinaryWriter writer, _OldHouse obj) {
    final fields = <Object?>[
      't',
      HouseUnitType.house,
      '14',
      null,
      null,
      null,
      HouseLanguage.ru,
      false,
      'h',
      null,
      <String>[],
    ];
    writer.writeByte(fields.length);
    for (var i = 0; i < fields.length; i++) {
      writer
        ..writeByte(i)
        ..write(fields[i]);
    }
  }
}

void main() {
  group('Legacy data compatibility', () {
    test('legacy Visit(0..5) is readable by new Visit model', () async {
      final tempDir = await Directory.systemTemp.createTemp('legacy_visit_');
      final oldHive = HiveImpl()..init(tempDir.path);
      oldHive.registerAdapter(_OldVisitAdapter());
      final oldVisitsBox = await oldHive.openBox<_OldVisit>('visits');
      await oldVisitsBox.put(
        'legacy_visit',
        _OldVisit(
          date: DateTime(2025, 12, 31),
          personName: 'Legacy Person',
          notes: 'legacy note',
          isReturnVisit: true,
          isStudy: false,
          id: 'legacy-id',
        ),
      );
      await oldHive.close();

      final newHive = HiveImpl()..init(tempDir.path);
      newHive.registerAdapter(VisitAdapter());
      newHive.registerAdapter(VisitSourceAdapter());
      final newVisitsBox = await newHive.openBox<Visit>('visits');
      final migratedVisit = newVisitsBox.get('legacy_visit');

      expect(migratedVisit, isNotNull);
      expect(migratedVisit!.personName, 'Legacy Person');
      expect(migratedVisit.isReturnVisit, isTrue);
      expect(migratedVisit.houseId, isNull);
      expect(migratedVisit.territoryId, isNull);
      expect(migratedVisit.visitSource, isNull);
      expect(migratedVisit.phone, isNull);
      expect(migratedVisit.nextMeeting, isNull);
      await newHive.close();
    });

    test('legacy TerritoryHouse(0..10) reads without notHomeAt', () async {
      final tempDir = await Directory.systemTemp.createTemp('legacy_house_');
      final oldHive = HiveImpl()..init(tempDir.path);
      oldHive
        ..registerAdapter(_OldHouseAdapter())
        ..registerAdapter(HouseUnitTypeAdapter())
        ..registerAdapter(HouseLanguageAdapter());
      final oldBox = await oldHive.openBox<_OldHouse>('territory_houses');
      await oldBox.put('h', _OldHouse());
      await oldHive.close();

      final newHive = HiveImpl()..init(tempDir.path);
      newHive
        ..registerAdapter(TerritoryHouseAdapter())
        ..registerAdapter(HouseUnitTypeAdapter())
        ..registerAdapter(HouseLanguageAdapter());
      final newBox = await newHive.openBox<TerritoryHouse>('territory_houses');

      expect(newBox.get('h')!.label, '14');
      expect(newBox.get('h')!.notHomeAt, isNull);
      await newHive.close();
    });

    test(
      'legacy UserSettings(only serviceType) is readable by new model',
      () async {
        final tempDir = await Directory.systemTemp.createTemp(
          'legacy_settings_',
        );
        final oldHive = HiveImpl()..init(tempDir.path);
        oldHive
          ..registerAdapter(_OldServiceTypeAdapter())
          ..registerAdapter(_OldUserSettingsAdapter());
        final oldSettingsBox = await oldHive.openBox('settings');
        await oldSettingsBox.put(
          'user_settings',
          const _OldUserSettings(serviceType: _OldServiceType.regularPioneer),
        );
        await oldHive.close();

        final newHive = HiveImpl()..init(tempDir.path);
        newHive
          ..registerAdapter(ServiceTypeAdapter())
          ..registerAdapter(UserSettingsAdapter());
        final newSettingsBox = await newHive.openBox('settings');
        final migratedSettings =
            newSettingsBox.get('user_settings') as UserSettings?;

        expect(migratedSettings, isNotNull);
        expect(migratedSettings!.serviceType, ServiceType.regularPioneer);
        expect(migratedSettings.standWebsiteUrl, isNull);
        expect(migratedSettings.standUsername, isNull);
        expect(migratedSettings.standPassword, isNull);
        expect(migratedSettings.standSession, isNull);
        expect(migratedSettings.standPendingVerifier, isNull);
        expect(migratedSettings.isSignedInToStand, isFalse);
        await newHive.close();
      },
    );

    test('UserSettings(0..7) keeps every value and gets blue accent', () async {
      final tempDir = await Directory.systemTemp.createTemp('legacy_accent_');
      final oldHive = HiveImpl()..init(tempDir.path);
      oldHive
        ..registerAdapter(_SettingsBeforeAccentAdapter())
        ..registerAdapter(ServiceTypeAdapter());
      final oldBox = await oldHive.openBox('settings');
      await oldBox.put('user_settings', _SettingsBeforeAccent());
      await oldHive.close();

      final newHive = HiveImpl()..init(tempDir.path);
      newHive
        ..registerAdapter(ServiceTypeAdapter())
        ..registerAdapter(UserSettingsAdapter());
      final box = await newHive.openBox('settings');
      final s = box.get('user_settings') as UserSettings;

      expect(s.serviceType, ServiceType.regularPioneer);
      expect(s.standWebsiteUrl, 'https://stand.example');
      expect(s.standUsername, 'user');
      expect(s.standPassword, 'secret');
      expect(s.standSession, 'session');
      expect(s.standDisplayName, 'Имя');
      expect(s.standPendingVerifier, 'verifier');
      expect(s.standPendingSince, DateTime(2026, 2, 3, 4, 5));
      expect(s.accentColor, isNull);
      expect(AppAccent.fromName(s.accentColor), AppAccent.blue);
      await newHive.close();
      await tempDir.delete(recursive: true);
    });
  });

  group('Storage migration runner', () {
    test('migration runs once and persists target schema version', () async {
      final tempDir = await Directory.systemTemp.createTemp('storage_once_');

      final firstInit = StorageService(hiveDirectoryPathOverride: tempDir.path);
      await firstInit.init();
      final firstMigrationAt = firstInit.lastMigrationAtForTesting;

      expect(firstInit.storageSchemaVersionForTesting, 2);
      expect(firstInit.lastMigrationStatusForTesting, 'success');
      expect(firstMigrationAt, isNotNull);

      await Hive.close();

      final secondInit = StorageService(
        hiveDirectoryPathOverride: tempDir.path,
      );
      await secondInit.init();
      expect(secondInit.storageSchemaVersionForTesting, 2);
      expect(secondInit.lastMigrationAtForTesting, firstMigrationAt);
      await Hive.close();
    });

    test('failed migration keeps version and data, creates backup', () async {
      final tempDir = await Directory.systemTemp.createTemp('storage_fail_');

      final seed = StorageService(
        hiveDirectoryPathOverride: tempDir.path,
        targetSchemaVersionOverrideForTesting: 1,
      );
      await seed.init();
      await seed.addVisit(
        Visit(
          date: DateTime(2026, 1, 10),
          personName: 'Seed person',
          id: 'seed-visit',
        ),
      );
      await seed.setStorageSchemaVersionForTesting(1);
      await Hive.close();

      final failing = StorageService(
        hiveDirectoryPathOverride: tempDir.path,
        forceMigrationFailureForTesting: true,
      );

      StorageMigrationException? captured;
      try {
        await failing.init();
      } on StorageMigrationException catch (e) {
        captured = e;
      }

      expect(captured, isNotNull);
      expect(captured!.fromVersion, 1);
      expect(captured.toVersion, 2);
      expect(captured.backupPath, isNotNull);
      expect(Directory(captured.backupPath!).existsSync(), isTrue);
      expect(failing.getAllVisits().length, 1);
      await Hive.close();

      final recovery = StorageService(
        hiveDirectoryPathOverride: tempDir.path,
        targetSchemaVersionOverrideForTesting: 1,
      );
      await recovery.init();
      final visits = recovery.getAllVisits();
      expect(visits.length, 1);
      expect(visits.first.id, 'seed-visit');
      expect(recovery.storageSchemaVersionForTesting, 1);
      await Hive.close();
    });
  });
}
