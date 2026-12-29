import 'package:flutter/foundation.dart';
import '../models/territory_record.dart';
import '../services/storage_service.dart';

class TerritoryRecordsProvider with ChangeNotifier {
  final StorageService _storageService;
  List<TerritoryRecord> _territoryRecords = [];
  bool _isLoading = false;

  TerritoryRecordsProvider(this._storageService);

  List<TerritoryRecord> get territoryRecords => _territoryRecords;
  bool get isLoading => _isLoading;

  Future<void> loadRecordsForTerritory(String territoryId) async {
    _isLoading = true;
    notifyListeners();

    _territoryRecords = _storageService.getTerritoryRecords(territoryId);
    _territoryRecords.sort((a, b) => b.date.compareTo(a.date));

    _isLoading = false;
    notifyListeners();
  }

  Future<void> addTerritoryRecord(TerritoryRecord record) async {
    await _storageService.addTerritoryRecord(record);
    await loadRecordsForTerritory(record.territoryId);
  }

  Future<void> updateTerritoryRecord(TerritoryRecord record) async {
    await _storageService.updateTerritoryRecord(record);
    await loadRecordsForTerritory(record.territoryId);
  }

  Future<void> deleteTerritoryRecord(String id, String territoryId) async {
    await _storageService.deleteTerritoryRecord(id);
    await loadRecordsForTerritory(territoryId);
  }
}

