// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'examination.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class ExaminationAdapter extends TypeAdapter<Examination> {
  @override
  final int typeId = 2;

  @override
  Examination read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return Examination(
      date: fields[0] as DateTime,
      hours: fields[1] as double,
      notes: fields[2] as String?,
      id: fields[3] as String?,
    );
  }

  @override
  void write(BinaryWriter writer, Examination obj) {
    writer
      ..writeByte(4)
      ..writeByte(0)
      ..write(obj.date)
      ..writeByte(1)
      ..write(obj.hours)
      ..writeByte(2)
      ..write(obj.notes)
      ..writeByte(3)
      ..write(obj.id);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ExaminationAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
