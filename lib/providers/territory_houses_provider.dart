import 'package:flutter/foundation.dart';

import '../models/territory_house.dart';
import '../services/storage_service.dart';

class TerritoryHousesProvider with ChangeNotifier {
  final StorageService _storageService;
  List<TerritoryHouse> _houses = [];
  bool _isLoading = false;

  TerritoryHousesProvider(this._storageService);

  List<TerritoryHouse> get houses => _houses;
  bool get isLoading => _isLoading;

  Future<void> loadHousesForTerritory(String territoryId) async {
    _isLoading = true;
    notifyListeners();

    _houses = _storageService.getTopLevelHousesForTerritory(territoryId);
    _houses.sort((a, b) => b.id.compareTo(a.id));

    _isLoading = false;
    notifyListeners();
  }

  List<TerritoryHouse> getApartmentsForHouse(String parentHouseId) {
    final apartments = _storageService.getApartmentsForHouse(parentHouseId);
    apartments.sort((a, b) {
      final ai = int.tryParse(a.label);
      final bi = int.tryParse(b.label);
      if (ai != null && bi != null) return ai.compareTo(bi);
      return a.label.compareTo(b.label);
    });
    return apartments;
  }

  Future<void> addTerritoryHouse(TerritoryHouse house) async {
    await _storageService.addTerritoryHouse(house);
    await loadHousesForTerritory(house.territoryId);
  }

  Future<void> addHouseWithApartments(
    TerritoryHouse house, {
    int? from,
    int? to,
  }) async {
    await _storageService.addTerritoryHouse(house);
    if (from != null && to != null) {
      final apartments = _buildApartments(
        parentHouseId: house.id,
        territoryId: house.territoryId,
        language: house.language,
        from: from,
        to: to,
      );
      await _storageService.addTerritoryHousesBatch(apartments);
    }
    await loadHousesForTerritory(house.territoryId);
  }

  Future<void> addApartmentsRange({
    required String parentHouseId,
    required String territoryId,
    required HouseLanguage language,
    required int from,
    required int to,
  }) async {
    final apartments = _buildApartments(
      parentHouseId: parentHouseId,
      territoryId: territoryId,
      language: language,
      from: from,
      to: to,
    );
    await _storageService.addTerritoryHousesBatch(apartments);
    await loadHousesForTerritory(territoryId);
  }

  Future<void> updateTerritoryHouse(TerritoryHouse house) async {
    await _storageService.updateTerritoryHouse(house);
    await loadHousesForTerritory(house.territoryId);
  }

  Future<void> deleteTerritoryHouse(String id, String territoryId) async {
    await _storageService.deleteTerritoryHouse(id);
    await loadHousesForTerritory(territoryId);
  }

  List<TerritoryHouse> _buildApartments({
    required String parentHouseId,
    required String territoryId,
    required HouseLanguage language,
    required int from,
    required int to,
  }) {
    final base = DateTime.now().millisecondsSinceEpoch;
    final list = <TerritoryHouse>[];
    var counter = 0;
    for (var i = from; i <= to; i++) {
      list.add(
        TerritoryHouse(
          id: (base + counter).toString(),
          territoryId: territoryId,
          unitType: HouseUnitType.apartment,
          label: i.toString(),
          language: language,
          parentHouseId: parentHouseId,
        ),
      );
      counter++;
    }
    return list;
  }
}
