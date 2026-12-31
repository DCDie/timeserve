import 'dart:io';

import 'package:e_stand_assistant/models/hour_entry.dart';
import 'package:e_stand_assistant/models/territory.dart';
import 'package:e_stand_assistant/models/territory_house.dart';
import 'package:e_stand_assistant/models/territory_record.dart';
import 'package:e_stand_assistant/models/visit.dart';
import 'package:e_stand_assistant/models/visit_record.dart';
import 'package:e_stand_assistant/providers/hours_provider.dart';
import 'package:e_stand_assistant/providers/territories_provider.dart';
import 'package:e_stand_assistant/providers/territory_houses_provider.dart';
import 'package:e_stand_assistant/providers/territory_records_provider.dart';
import 'package:e_stand_assistant/providers/visit_records_provider.dart';
import 'package:e_stand_assistant/providers/visits_provider.dart';
import 'package:e_stand_assistant/services/storage_service.dart';
import 'package:e_stand_assistant/utils/time_formatter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

TerritoryHouse _unit(
  String id,
  String label, {
  String? parent,
  HouseUnitType type = HouseUnitType.house,
}) => TerritoryHouse(
  id: id,
  territoryId: 't',
  unitType: type,
  label: label,
  parentHouseId: parent,
);

void main() {
  late Directory tempDir;
  late StorageService storage;

  Future<StorageService> openStorage() async {
    final s = StorageService(hiveDirectoryPathOverride: tempDir.path);
    await s.init();
    return s;
  }

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('android_data_test_');
    storage = await openStorage();
  });

  tearDown(() async {
    await Hive.close();
    await tempDir.delete(recursive: true);
  });

  test('study counts in its own month and months with records', () async {
    final visits = VisitsProvider(storage);
    visits.setSelectedMonth(DateTime(2026, 11));
    await visits.addVisit(
      Visit(
        id: 'v',
        date: DateTime(2026, 10, 5),
        personName: 'Анна',
        isStudy: true,
      ),
    );
    expect(visits.currentMonthStudies, 0);

    // Статистика обновляется сама после записи посещения.
    final records = VisitRecordsProvider(storage);
    for (final (id, day) in [('r1', 3), ('r2', 20)]) {
      await records.addRecord(
        VisitRecord(id: id, visitId: 'v', date: DateTime(2026, 11, day)),
      );
    }
    expect(visits.currentMonthStudies, 1);
    expect(visits.currentMonthStudyNames, ['Анна']);
    expect(storage.getAutoStudiesForMonth(2026, 10), 1);
    expect(storage.getAutoStudiesForMonth(2026, 12), 0);
    expect(storage.getMonthlyAutoStudies(), {'2026-10': 1, '2026-11': 1});

    await records.deleteRecord('r1', 'v');
    await records.deleteRecord('r2', 'v');
    expect(visits.currentMonthStudies, 0);
    visits.dispose();
  });

  test('clearing a manual study count returns to automatic', () async {
    final visits = VisitsProvider(storage);
    final month = DateTime(2026, 10);
    visits.setSelectedMonth(month);
    await visits.addVisit(
      Visit(date: month, personName: 'Анна', isStudy: true),
    );
    await visits.setManualStudies(month, 5);
    expect(visits.currentMonthStudies, 5);
    expect(visits.hasManualStudies(month), isTrue);

    await visits.clearManualStudies(month);
    expect(visits.hasManualStudies(month), isFalse);
    expect(visits.currentMonthStudies, 1);
    visits.dispose();
  });

  test('refreshToday moves only a selection that was on today', () {
    var now = DateTime(2026, 10, 31, 23, 50);
    final hours = HoursProvider(storage, now: () => now);
    expect(hours.refreshToday(), isFalse);

    now = DateTime(2026, 11, 1, 0, 5);
    expect(hours.refreshToday(), isTrue);
    expect(hours.selectedDay, DateTime(2026, 11, 1));
    expect(hours.selectedMonth, DateTime(2026, 11));

    now = DateTime(2026, 11, 2);
    expect(hours.refreshToday(), isFalse);
    expect(hours.selectedDay, DateTime(2026, 11, 2));

    hours.setSelectedDay(DateTime(2026, 10, 10));
    now = DateTime(2026, 11, 3);
    expect(hours.refreshToday(), isFalse);
    expect(hours.selectedDay, DateTime(2026, 10, 10));
    hours.dispose();
  });

  test('hour entry note survives an edit', () async {
    final hours = HoursProvider(storage);
    final entry = HourEntry(
      id: 'h',
      date: DateTime(2026, 10, 1),
      hours: 1,
      notes: 'парк',
    );
    await hours.addHourEntry(entry);
    await hours.updateHourEntry(entry..hours = 2);
    await Hive.close();
    storage = await openStorage();
    expect(storage.getAllHourEntries().single.notes, 'парк');
    hours.dispose();
  });

  test('deleted records can be put back with the same id', () async {
    final hours = HoursProvider(storage);
    final visitRecords = VisitRecordsProvider(storage);
    final territoryRecords = TerritoryRecordsProvider(storage);
    final date = DateTime(2026, 10, 1);
    final entry = HourEntry(id: 'h', date: date, hours: 1);
    final visitRecord = VisitRecord(id: 'r', visitId: 'v', date: date);
    final territoryRecord = TerritoryRecord(
      id: 'tr',
      territoryId: 't',
      date: date,
    );
    await hours.addHourEntry(entry);
    await visitRecords.addRecord(visitRecord);
    await territoryRecords.addTerritoryRecord(territoryRecord);

    await hours.deleteHourEntry('h');
    await visitRecords.deleteRecord('r', 'v');
    await territoryRecords.deleteTerritoryRecord('tr', 't');
    await hours.addHourEntry(entry);
    await visitRecords.addRecord(visitRecord);
    await territoryRecords.addTerritoryRecord(territoryRecord);

    expect(storage.getAllHourEntries().single.id, 'h');
    expect(storage.getVisitRecords('v').single.id, 'r');
    expect(storage.getTerritoryRecords('t').single.id, 'tr');
    hours.dispose();
  });

  test('overlapping apartment ranges skip existing labels', () async {
    final houses = TerritoryHousesProvider(storage);
    await houses.addTerritoryHouse(_unit('h', '14'));
    await houses.addTerritoryHouse(
      _unit('a', ' 2 ', parent: 'h', type: HouseUnitType.apartment),
    );

    Future<({int created, List<String> skipped})> add(int from, int to) =>
        houses.addApartmentsRange(
          parentHouseId: 'h',
          territoryId: 't',
          language: HouseLanguage.ru,
          from: from,
          to: to,
        );
    final first = await add(1, 3);
    expect(first.created, 2);
    expect(first.skipped, ['2']);
    final second = await add(2, 5);
    expect(second.created, 2);
    expect(second.skipped, ['2', '3']);
    expect(houses.getApartmentsForHouse('h'), hasLength(5));

    expect(houses.apartmentExists('h', '2 '), isTrue);
    expect(houses.apartmentExists('h', '2', exceptId: 'a'), isFalse);
    expect(planApartmentRange(['1'], 1, 2).added, [2]);
  });

  test('кв. 5, кв 5 и квартира 5 — это 5', () async {
    final houses = TerritoryHousesProvider(storage);
    await houses.addTerritoryHouse(_unit('h', '14'));
    for (final (id, label) in [
      ('a', 'кв. 5'),
      ('b', 'Кв 6'),
      ('c', 'квартира 7'),
    ]) {
      await houses.addTerritoryHouse(
        _unit(id, label, parent: 'h', type: HouseUnitType.apartment),
      );
    }
    expect(houses.apartmentExists('h', '5'), isTrue);
    expect(houses.apartmentExists('h', 'кв.6'), isTrue);
    expect(houses.apartmentExists('h', '7'), isTrue);
    expect(planApartmentRange(['кв. 5', 'кв 6', 'квартира 7'], 4, 8).added, [
      4,
      8,
    ]);
    // Только этот префикс.
    expect(planApartmentRange(['дом 5', 'квартал 6'], 5, 6).added, [5, 6]);
  });

  test('colliding house ids do not overwrite each other', () async {
    await storage.addTerritoryHouse(_unit('100', '1'));
    await storage.addTerritoryHousesBatch([
      _unit('100', '2'),
      _unit('101', '3'),
    ]);
    await storage.addTerritoryHouse(_unit('101', '4'));
    expect(storage.getAllTerritoryHouses().map((h) => h.label).toSet(), {
      '1',
      '2',
      '3',
      '4',
    });
  });

  test('a house with apartments stays a house', () async {
    await storage.addTerritoryHouse(_unit('h', '14'));
    await storage.addTerritoryHouse(
      _unit('a', '1', parent: 'h', type: HouseUnitType.apartment),
    );
    await storage.updateTerritoryHouse(
      _unit('h', '14', type: HouseUnitType.apartment),
    );
    expect(
      storage.getTopLevelHousesForTerritory('t').single.unitType,
      HouseUnitType.house,
    );
    expect(storage.hasApartments('h'), isTrue);
  });

  test('territory is found by trimmed number', () async {
    final territories = TerritoriesProvider(storage);
    await territories.addTerritory(Territory(id: 't', fieldNumber: '12'));
    expect(territories.territoryByNumber(' 12 ')?.id, 't');
    expect(territories.territoryByNumber('12', exceptId: 't'), isNull);
  });

  test('visit source uses current names, snapshots after deletion', () async {
    await storage.addTerritory(Territory(id: 't', fieldNumber: '12'));
    await storage.addTerritoryHouse(_unit('h', 'дом 14'));
    await storage.addTerritoryHouse(
      _unit('a', '5', parent: 'h', type: HouseUnitType.apartment),
    );
    final visit = Visit(
      date: DateTime(2026, 10, 1),
      personName: 'Анна',
      houseId: 'a',
      territoryId: 't',
      territoryFieldNumberSnapshot: '7',
      houseLabelSnapshot: '5',
    );
    expect(storage.getVisitSourceLabel(visit), 'Участок 12, дом 14, кв. 5');

    visit.houseId = 'h';
    expect(storage.getVisitSourceLabel(visit), 'Участок 12, дом 14');
    final manual = Visit(date: DateTime(2026, 10, 1), personName: 'Пётр');
    expect(storage.getVisitSourceLabel(manual), isNull);
    visit.houseId = 'a';

    await storage.deleteTerritory('t');
    expect(storage.getVisitSourceLabel(visit), 'Участок 7, 5');
  });

  test('new nullable fields survive a restart', () async {
    final when = DateTime(2026, 10, 2, 18);
    await storage.addVisit(
      Visit(
        id: 'v',
        date: when,
        personName: 'Анна',
        phone: '123',
        nextMeeting: when,
      ),
    );
    await storage.addTerritoryHouse(_unit('h', '1')..notHomeAt = when);
    await Hive.close();
    storage = await openStorage();
    expect(storage.getAllVisits().single.phone, '123');
    expect(storage.getAllVisits().single.nextMeeting, when);
    expect(storage.getAllTerritoryHouses().single.notHomeAt, when);
  });

  test('non-finite hours are rejected', () {
    expect(TimeFormatter.parseHoursInput('Infinity'), isNull);
    expect(TimeFormatter.parseHoursInput('1e400'), isNull);
    expect(TimeFormatter.parseHoursInput('NaN'), isNull);
  });
}
