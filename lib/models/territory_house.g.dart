// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'territory_house.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class TerritoryHouseAdapter extends TypeAdapter<TerritoryHouse> {
  @override
  final int typeId = 13;

  @override
  TerritoryHouse read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return TerritoryHouse(
      territoryId: fields[0] as String,
      unitType: fields[1] as HouseUnitType,
      label: fields[2] as String,
      notes: fields[3] as String?,
      latitude: fields[4] as double?,
      longitude: fields[5] as double?,
      language: fields[6] as HouseLanguage,
      isHardRefusal: fields[7] as bool,
      parentHouseId: fields[9] as String?,
      id: fields[8] as String?,
      photoPaths: (fields[10] as List?)?.cast<String>(),
      notHomeAt: fields[11] as DateTime?,
    );
  }

  @override
  void write(BinaryWriter writer, TerritoryHouse obj) {
    writer
      ..writeByte(12)
      ..writeByte(0)
      ..write(obj.territoryId)
      ..writeByte(1)
      ..write(obj.unitType)
      ..writeByte(2)
      ..write(obj.label)
      ..writeByte(3)
      ..write(obj.notes)
      ..writeByte(4)
      ..write(obj.latitude)
      ..writeByte(5)
      ..write(obj.longitude)
      ..writeByte(6)
      ..write(obj.language)
      ..writeByte(7)
      ..write(obj.isHardRefusal)
      ..writeByte(8)
      ..write(obj.id)
      ..writeByte(9)
      ..write(obj.parentHouseId)
      ..writeByte(10)
      ..write(obj.photoPaths)
      ..writeByte(11)
      ..write(obj.notHomeAt);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TerritoryHouseAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}

class HouseUnitTypeAdapter extends TypeAdapter<HouseUnitType> {
  @override
  final int typeId = 11;

  @override
  HouseUnitType read(BinaryReader reader) {
    switch (reader.readByte()) {
      case 0:
        return HouseUnitType.house;
      case 1:
        return HouseUnitType.apartment;
      default:
        return HouseUnitType.house;
    }
  }

  @override
  void write(BinaryWriter writer, HouseUnitType obj) {
    switch (obj) {
      case HouseUnitType.house:
        writer.writeByte(0);
        break;
      case HouseUnitType.apartment:
        writer.writeByte(1);
        break;
    }
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HouseUnitTypeAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}

class HouseLanguageAdapter extends TypeAdapter<HouseLanguage> {
  @override
  final int typeId = 12;

  @override
  HouseLanguage read(BinaryReader reader) {
    switch (reader.readByte()) {
      case 0:
        return HouseLanguage.ru;
      case 1:
        return HouseLanguage.ro;
      case 2:
        return HouseLanguage.en;
      default:
        return HouseLanguage.ru;
    }
  }

  @override
  void write(BinaryWriter writer, HouseLanguage obj) {
    switch (obj) {
      case HouseLanguage.ru:
        writer.writeByte(0);
        break;
      case HouseLanguage.ro:
        writer.writeByte(1);
        break;
      case HouseLanguage.en:
        writer.writeByte(2);
        break;
    }
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HouseLanguageAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
