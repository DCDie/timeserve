// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'territory_record.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class TerritoryRecordAdapter extends TypeAdapter<TerritoryRecord> {
  @override
  final int typeId = 8;

  @override
  TerritoryRecord read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return TerritoryRecord(
      date: fields[0] as DateTime,
      territoryId: fields[2] as String,
      notes: fields[1] as String?,
      id: fields[3] as String?,
    );
  }

  @override
  void write(BinaryWriter writer, TerritoryRecord obj) {
    writer
      ..writeByte(4)
      ..writeByte(0)
      ..write(obj.date)
      ..writeByte(1)
      ..write(obj.notes)
      ..writeByte(2)
      ..write(obj.territoryId)
      ..writeByte(3)
      ..write(obj.id);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TerritoryRecordAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
