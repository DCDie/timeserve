import 'package:e_stand_assistant/models/territory_house.dart';
import 'package:e_stand_assistant/providers/territory_houses_provider.dart';
import 'package:e_stand_assistant/services/storage_service.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeTerritoryHousesStorageService extends StorageService {
  final Map<String, TerritoryHouse> _housesById = <String, TerritoryHouse>{};

  @override
  List<TerritoryHouse> getHousesForTerritory(String territoryId) {
    return _housesById.values
        .where((house) => house.territoryId == territoryId)
        .toList();
  }

  // TerritoryHousesProvider читает именно эти два метода. Без подмены они
  // уходят в неоткрытый Hive-бокс и возвращают пустой список, из-за чего
  // тесты видели 0 домов вместо сохранённых.
  @override
  List<TerritoryHouse> getTopLevelHousesForTerritory(String territoryId) {
    return _housesById.values
        .where(
          (house) =>
              house.territoryId == territoryId && house.parentHouseId == null,
        )
        .toList();
  }

  @override
  List<TerritoryHouse> getApartmentsForHouse(String parentHouseId) {
    return _housesById.values
        .where((house) => house.parentHouseId == parentHouseId)
        .toList();
  }

  @override
  Future<void> addTerritoryHouse(TerritoryHouse house) async {
    _housesById[house.id] = house;
  }

  @override
  Future<void> updateTerritoryHouse(TerritoryHouse house) async {
    _housesById[house.id] = house;
  }

  @override
  Future<void> deleteTerritoryHouse(String id) async {
    _housesById.remove(id);
  }
}

void main() {
  group('TerritoryHousesProvider', () {
    test('loads houses for territory sorted by id descending', () async {
      final storage = FakeTerritoryHousesStorageService();
      await storage.addTerritoryHouse(
        TerritoryHouse(
          id: '1',
          territoryId: 't-1',
          unitType: HouseUnitType.house,
          label: 'Дом 1',
        ),
      );
      await storage.addTerritoryHouse(
        TerritoryHouse(
          id: '3',
          territoryId: 't-1',
          unitType: HouseUnitType.apartment,
          label: 'Кв. 3',
        ),
      );
      await storage.addTerritoryHouse(
        TerritoryHouse(
          id: '2',
          territoryId: 't-2',
          unitType: HouseUnitType.house,
          label: 'Дом 2',
        ),
      );

      final provider = TerritoryHousesProvider(storage);
      await provider.loadHousesForTerritory('t-1');

      expect(provider.houses.length, 2);
      expect(provider.houses.first.id, '3');
      expect(provider.houses.last.id, '1');
    });

    test('add/update/delete refreshes current territory houses', () async {
      final storage = FakeTerritoryHousesStorageService();
      final provider = TerritoryHousesProvider(storage);

      final created = TerritoryHouse(
        id: 'h-1',
        territoryId: 't-1',
        unitType: HouseUnitType.house,
        label: 'Дом 9',
        language: HouseLanguage.ro,
      );

      await provider.addTerritoryHouse(created);
      expect(provider.houses.length, 1);
      expect(provider.houses.first.label, 'Дом 9');
      expect(provider.houses.first.language, HouseLanguage.ro);

      final updated = TerritoryHouse(
        id: 'h-1',
        territoryId: 't-1',
        unitType: HouseUnitType.apartment,
        label: 'Кв. 9',
        isHardRefusal: true,
        language: HouseLanguage.en,
      );

      await provider.updateTerritoryHouse(updated);
      expect(provider.houses.length, 1);
      expect(provider.houses.first.unitType, HouseUnitType.apartment);
      expect(provider.houses.first.label, 'Кв. 9');
      expect(provider.houses.first.isHardRefusal, isTrue);
      expect(provider.houses.first.language, HouseLanguage.en);

      await provider.deleteTerritoryHouse('h-1', 't-1');
      expect(provider.houses, isEmpty);
    });
  });
}
