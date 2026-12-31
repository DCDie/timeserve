import 'package:hive/hive.dart';

part 'territory_house.g.dart';

@HiveType(typeId: 11)
enum HouseUnitType {
  @HiveField(0)
  house,
  @HiveField(1)
  apartment,
}

@HiveType(typeId: 12)
enum HouseLanguage {
  @HiveField(0)
  ru,
  @HiveField(1)
  ro,
  @HiveField(2)
  en,
}

@HiveType(typeId: 13)
class TerritoryHouse extends HiveObject {
  @HiveField(0)
  String territoryId;

  @HiveField(1)
  HouseUnitType unitType;

  @HiveField(2)
  String label;

  @HiveField(3)
  String? notes;

  @HiveField(4)
  double? latitude;

  @HiveField(5)
  double? longitude;

  @HiveField(6)
  HouseLanguage language;

  @HiveField(7)
  bool isHardRefusal;

  @HiveField(8)
  String id;

  @HiveField(9)
  String? parentHouseId;

  @HiveField(10)
  List<String> photoPaths;

  @HiveField(11)
  DateTime? notHomeAt;

  TerritoryHouse({
    required this.territoryId,
    required this.unitType,
    required this.label,
    this.notes,
    this.latitude,
    this.longitude,
    this.language = HouseLanguage.ru,
    this.isHardRefusal = false,
    this.parentHouseId,
    this.notHomeAt,
    String? id,
    List<String>? photoPaths,
  })  : photoPaths = photoPaths ?? [],
        id = id ?? DateTime.now().millisecondsSinceEpoch.toString();
}

extension HouseUnitTypeX on HouseUnitType {
  String get displayName {
    switch (this) {
      case HouseUnitType.house:
        return 'Дом';
      case HouseUnitType.apartment:
        return 'Квартира';
    }
  }

  String get code {
    switch (this) {
      case HouseUnitType.house:
        return 'house';
      case HouseUnitType.apartment:
        return 'apartment';
    }
  }
}

extension HouseLanguageX on HouseLanguage {
  String get displayName {
    switch (this) {
      case HouseLanguage.ru:
        return 'Русский';
      case HouseLanguage.ro:
        return 'Румынский';
      case HouseLanguage.en:
        return 'Английский';
    }
  }

  String get code {
    switch (this) {
      case HouseLanguage.ru:
        return 'ru';
      case HouseLanguage.ro:
        return 'ro';
      case HouseLanguage.en:
        return 'en';
    }
  }
}
