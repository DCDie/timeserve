// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'hour_entry.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class HourEntryAdapter extends TypeAdapter<HourEntry> {
  @override
  final int typeId = 9;

  @override
  HourEntry read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return HourEntry(
      date: fields[0] as DateTime,
      hours: fields[1] as double,
      examinationId: fields[2] as String?,
      notes: fields[3] as String?,
      id: fields[4] as String?,
      video: fields[5] as int,
      books: fields[6] as int,
      journals: fields[7] as int,
      brochures: fields[8] as int,
      booklets: fields[9] as int,
      invitations: fields[10] as int,
      creditHours: (fields[11] as double?) ?? 0.0,
    );
  }

  @override
  void write(BinaryWriter writer, HourEntry obj) {
    writer
      ..writeByte(12)
      ..writeByte(0)
      ..write(obj.date)
      ..writeByte(1)
      ..write(obj.hours)
      ..writeByte(2)
      ..write(obj.examinationId)
      ..writeByte(3)
      ..write(obj.notes)
      ..writeByte(4)
      ..write(obj.id)
      ..writeByte(5)
      ..write(obj.video)
      ..writeByte(6)
      ..write(obj.books)
      ..writeByte(7)
      ..write(obj.journals)
      ..writeByte(8)
      ..write(obj.brochures)
      ..writeByte(9)
      ..write(obj.booklets)
      ..writeByte(10)
      ..write(obj.invitations)
      ..writeByte(11)
      ..write(obj.creditHours);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HourEntryAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
