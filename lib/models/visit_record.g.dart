// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'visit_record.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class VisitRecordAdapter extends TypeAdapter<VisitRecord> {
  @override
  final int typeId = 6;

  @override
  VisitRecord read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return VisitRecord(
      date: fields[0] as DateTime,
      visitId: fields[2] as String,
      notes: fields[1] as String?,
      id: fields[3] as String?,
    );
  }

  @override
  void write(BinaryWriter writer, VisitRecord obj) {
    writer
      ..writeByte(4)
      ..writeByte(0)
      ..write(obj.date)
      ..writeByte(1)
      ..write(obj.notes)
      ..writeByte(2)
      ..write(obj.visitId)
      ..writeByte(3)
      ..write(obj.id);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is VisitRecordAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
