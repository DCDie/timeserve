// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'territory.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class TerritoryAdapter extends TypeAdapter<Territory> {
  @override
  final int typeId = 3;

  @override
  Territory read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return Territory(
      fieldNumber: fields[0] as String,
      postalCode: fields[1] as String?,
      notes: fields[2] as String?,
      photoPaths: (fields[3] as List?)?.cast<String>(),
      id: fields[4] as String?,
    );
  }

  @override
  void write(BinaryWriter writer, Territory obj) {
    writer
      ..writeByte(5)
      ..writeByte(0)
      ..write(obj.fieldNumber)
      ..writeByte(1)
      ..write(obj.postalCode)
      ..writeByte(2)
      ..write(obj.notes)
      ..writeByte(3)
      ..write(obj.photoPaths)
      ..writeByte(4)
      ..write(obj.id);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TerritoryAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
