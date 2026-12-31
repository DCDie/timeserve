import 'package:flutter/foundation.dart';
import '../models/territory.dart';
import '../services/storage_service.dart';

class TerritoriesProvider with ChangeNotifier {
  final StorageService _storageService;
  List<Territory> _territories = [];
  bool _isLoading = false;

  TerritoriesProvider(this._storageService) {
    loadTerritories();
  }

  List<Territory> get territories => _territories;
  bool get isLoading => _isLoading;

  Future<void> loadTerritories() async {
    _isLoading = true;
    notifyListeners();
    
    _territories = _storageService.getAllTerritories();
    _territories.sort((a, b) => b.id.compareTo(a.id));
    
    _isLoading = false;
    notifyListeners();
  }

  Territory? territoryByNumber(String number, {String? exceptId}) {
    final wanted = number.trim();
    for (final t in _territories) {
      if (t.id != exceptId && t.fieldNumber.trim() == wanted) return t;
    }
    return null;
  }

  Future<void> addTerritory(Territory territory) async {
    await _storageService.addTerritory(territory);
    await loadTerritories();
  }

  Future<void> updateTerritory(Territory territory) async {
    await _storageService.updateTerritory(territory);
    await loadTerritories();
  }

  Future<void> deleteTerritory(String id) async {
    await _storageService.deleteTerritory(id);
    await loadTerritories();
  }
}

