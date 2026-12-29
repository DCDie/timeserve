import 'dart:io';

import 'package:e_stand_assistant/models/territory_house.dart';
import 'package:e_stand_assistant/models/visit.dart';
import 'package:e_stand_assistant/models/visit_record.dart';
import 'package:e_stand_assistant/providers/territory_houses_provider.dart';
import 'package:e_stand_assistant/services/storage_service.dart';
import 'package:e_stand_assistant/utils/photo_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

void main() {
  late Directory dir;
  late StorageService storage;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('territory_data_');
    storage = StorageService(hiveDirectoryPathOverride: dir.path);
    await storage.init();
  });

  tearDown(() async {
    await Hive.close();
    await dir.delete(recursive: true);
  });

  test('photo resolves from old absolute path and from bare name', () {
    final file = File('${dir.path}/a.jpg')..writeAsStringSync('x');
    // Путь из прошлой установки приложения.
    expect(PhotoStorage.resolve('/old/container/a.jpg').path, file.path);
    expect(PhotoStorage.resolve('a.jpg').path, file.path);
  });

  test('deleteVisit removes its records only', () async {
    await storage.addVisit(
      Visit(date: DateTime(2026), personName: 'A', id: 'v1'),
    );
    for (final id in ['v1', 'v2']) {
      await storage.addVisitRecord(
        VisitRecord(date: DateTime(2026), visitId: id, id: 'r$id'),
      );
    }
    await storage.deleteVisit('v1');
    expect(storage.getAllVisitRecords().map((r) => r.visitId), ['v2']);
  });

  test('deleting a house removes its apartments and photos only', () async {
    final photo = File('${dir.path}/p.jpg')..writeAsStringSync('x');
    TerritoryHouse house(String id, {String? parent, List<String>? photos}) =>
        TerritoryHouse(
          id: id,
          territoryId: 't',
          unitType: HouseUnitType.house,
          label: id,
          parentHouseId: parent,
          photoPaths: photos,
        );
    await storage.addTerritoryHousesBatch([
      house('1'),
      house('1a', parent: '1', photos: ['p.jpg']),
      house('2'),
      house('2a', parent: '2'),
    ]);
    await storage.deleteTerritoryHouse('1');
    expect(storage.getAllTerritoryHouses().map((h) => h.id), ['2', '2a']);
    expect(photo.existsSync(), isFalse);
  });

  test('plural, range limit and natural order', () {
    String word(int n) => pluralRu(n, 'квартиру', 'квартиры', 'квартир');
    expect([1, 2, 5, 11, 21, 24].map(word), [
      'квартиру',
      'квартиры',
      'квартир',
      'квартир',
      'квартиру',
      'квартиры',
    ]);
    expect(validateApartmentRange('1', '300'), isNull);
    expect(
      validateApartmentRange('1', '301'),
      'Не больше 300 квартир за раз',
    );
    expect(compareHouseLabels('дом 2', 'дом 12'), isNegative);
  });
}
