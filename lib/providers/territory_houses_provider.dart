import 'package:flutter/foundation.dart';

import '../models/territory_house.dart';
import '../services/storage_service.dart';

const int maxApartmentsPerRange = 300;

/// Проверка диапазона «от–до» при создании квартир.
String? validateApartmentRange(String fromText, String toText) {
  if (fromText.trim().isEmpty || toText.trim().isEmpty) {
    return 'Заполните оба поля';
  }
  final from = int.tryParse(fromText.trim());
  final to = int.tryParse(toText.trim());
  if (from == null || to == null || from < 1 || to < 1) {
    return 'Только положительные числа';
  }
  if (from > to) return '«От» должно быть ≤ «До»';
  if (to - from >= maxApartmentsPerRange) {
    return 'Не больше $maxApartmentsPerRange квартир за раз';
  }
  return null;
}

/// Русская форма слова для числа: 1 квартира, 2 квартиры, 5 квартир.
String pluralRu(int n, String one, String few, String many) {
  final tens = n % 100;
  final units = n % 10;
  if (tens >= 11 && tens <= 14) return many;
  if (units == 1) return one;
  if (units >= 2 && units <= 4) return few;
  return many;
}

/// «дом 2» раньше «дом 12»: числа внутри меток сравниваются как числа.
int compareHouseLabels(String a, String b) {
  final prefix = RegExp(r'^\s*(дом|кв\.?)\s*');
  final chunk = RegExp(r'\d+|\D+');
  List<String> split(String label) => chunk
      .allMatches(label.toLowerCase().replaceFirst(prefix, ''))
      .map((m) => m[0]!)
      .toList();
  final left = split(a);
  final right = split(b);
  for (var i = 0; i < left.length && i < right.length; i++) {
    final x = int.tryParse(left[i]);
    final y = int.tryParse(right[i]);
    final result = x != null && y != null
        ? x.compareTo(y)
        : left[i].compareTo(right[i]);
    if (result != 0) return result;
  }
  return left.length.compareTo(right.length);
}

/// «кв. 5», «кв 5», «квартира 5» и «5» — одна квартира.
String _labelKey(String label) => label.trim().toLowerCase().replaceFirst(
  RegExp(r'^(квартира|кв\.?)\s*(?=\d)'),
  '',
);

/// Какие номера диапазона будут созданы, а какие уже есть (для предпросмотра).
({List<int> added, List<int> skipped}) planApartmentRange(
  Iterable<String> existingLabels,
  int from,
  int to,
) {
  final existing = existingLabels.map(_labelKey).toSet();
  final added = <int>[];
  final skipped = <int>[];
  for (var i = from; i <= to; i++) {
    (existing.contains('$i') ? skipped : added).add(i);
  }
  return (added: added, skipped: skipped);
}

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
    _houses.sort((a, b) => compareHouseLabels(a.label, b.label));

    _isLoading = false;
    notifyListeners();
  }

  List<TerritoryHouse> getApartmentsForHouse(String parentHouseId) {
    final apartments = _storageService.getApartmentsForHouse(parentHouseId);
    apartments.sort((a, b) => compareHouseLabels(a.label, b.label));
    return apartments;
  }

  bool hasApartments(String houseId) => _storageService.hasApartments(houseId);

  bool apartmentExists(String parentHouseId, String label, {String? exceptId}) {
    final key = _labelKey(label);
    return _storageService
        .getApartmentsForHouse(parentHouseId)
        .any((a) => a.id != exceptId && _labelKey(a.label) == key);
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
        // Дом только что создан, пропускать нечего.
        numbers: planApartmentRange(const [], from, to).added,
      );
      await _storageService.addTerritoryHousesBatch(apartments);
    }
    await loadHousesForTerritory(house.territoryId);
  }

  Future<({int created, List<String> skipped})> addApartmentsRange({
    required String parentHouseId,
    required String territoryId,
    required HouseLanguage language,
    required int from,
    required int to,
  }) async {
    final plan = planApartmentRange(
      _storageService.getApartmentsForHouse(parentHouseId).map((a) => a.label),
      from,
      to,
    );
    final apartments = _buildApartments(
      parentHouseId: parentHouseId,
      territoryId: territoryId,
      language: language,
      numbers: plan.added,
    );
    await _storageService.addTerritoryHousesBatch(apartments);
    await loadHousesForTerritory(territoryId);
    return (
      created: apartments.length,
      skipped: [for (final n in plan.skipped) '$n'],
    );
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
    required List<int> numbers,
  }) {
    final base = DateTime.now().millisecondsSinceEpoch;
    return [
      for (var i = 0; i < numbers.length; i++)
        TerritoryHouse(
          id: (base + i).toString(),
          territoryId: territoryId,
          unitType: HouseUnitType.apartment,
          label: numbers[i].toString(),
          language: language,
          parentHouseId: parentHouseId,
        ),
    ];
  }
}
