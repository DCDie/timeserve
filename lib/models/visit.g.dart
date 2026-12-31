// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'visit.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class VisitAdapter extends TypeAdapter<Visit> {
  @override
  final int typeId = 7;

  @override
  Visit read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return Visit(
      date: fields[0] as DateTime,
      personName: fields[1] as String,
      notes: fields[2] as String?,
      isReturnVisit: fields[3] as bool,
      isStudy: fields[4] as bool,
      houseId: fields[6] as String?,
      territoryId: fields[7] as String?,
      territoryFieldNumberSnapshot: fields[8] as String?,
      houseLabelSnapshot: fields[9] as String?,
      visitSource: fields[10] as VisitSource?,
      phone: fields[11] as String?,
      nextMeeting: fields[12] as DateTime?,
      id: fields[5] as String?,
    );
  }

  @override
  void write(BinaryWriter writer, Visit obj) {
    writer
      ..writeByte(13)
      ..writeByte(0)
      ..write(obj.date)
      ..writeByte(1)
      ..write(obj.personName)
      ..writeByte(2)
      ..write(obj.notes)
      ..writeByte(3)
      ..write(obj.isReturnVisit)
      ..writeByte(4)
      ..write(obj.isStudy)
      ..writeByte(5)
      ..write(obj.id)
      ..writeByte(6)
      ..write(obj.houseId)
      ..writeByte(7)
      ..write(obj.territoryId)
      ..writeByte(8)
      ..write(obj.territoryFieldNumberSnapshot)
      ..writeByte(9)
      ..write(obj.houseLabelSnapshot)
      ..writeByte(10)
      ..write(obj.visitSource)
      ..writeByte(11)
      ..write(obj.phone)
      ..writeByte(12)
      ..write(obj.nextMeeting);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is VisitAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}

class VisitSourceAdapter extends TypeAdapter<VisitSource> {
  @override
  final int typeId = 10;

  @override
  VisitSource read(BinaryReader reader) {
    switch (reader.readByte()) {
      case 0:
        return VisitSource.manual;
      case 1:
        return VisitSource.house;
      default:
        return VisitSource.manual;
    }
  }

  @override
  void write(BinaryWriter writer, VisitSource obj) {
    switch (obj) {
      case VisitSource.manual:
        writer.writeByte(0);
        break;
      case VisitSource.house:
        writer.writeByte(1);
        break;
    }
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is VisitSourceAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
