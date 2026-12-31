// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'user_settings.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class UserSettingsAdapter extends TypeAdapter<UserSettings> {
  @override
  final int typeId = 5;

  @override
  UserSettings read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return UserSettings(
      serviceType: fields[0] as ServiceType,
      standWebsiteUrl: fields[1] as String?,
      standUsername: fields[2] as String?,
      standPassword: fields[3] as String?,
      standSession: fields[4] as String?,
      standDisplayName: fields[5] as String?,
      standPendingVerifier: fields[6] as String?,
      standPendingSince: fields[7] as DateTime?,
      accentColor: fields[8] as String?,
    );
  }

  @override
  void write(BinaryWriter writer, UserSettings obj) {
    writer
      ..writeByte(9)
      ..writeByte(0)
      ..write(obj.serviceType)
      ..writeByte(1)
      ..write(obj.standWebsiteUrl)
      ..writeByte(2)
      ..write(obj.standUsername)
      ..writeByte(3)
      ..write(obj.standPassword)
      ..writeByte(4)
      ..write(obj.standSession)
      ..writeByte(5)
      ..write(obj.standDisplayName)
      ..writeByte(6)
      ..write(obj.standPendingVerifier)
      ..writeByte(7)
      ..write(obj.standPendingSince)
      ..writeByte(8)
      ..write(obj.accentColor);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is UserSettingsAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}

class ServiceTypeAdapter extends TypeAdapter<ServiceType> {
  @override
  final int typeId = 4;

  @override
  ServiceType read(BinaryReader reader) {
    switch (reader.readByte()) {
      case 0:
        return ServiceType.publisher;
      case 1:
        return ServiceType.auxiliaryPioneer;
      case 2:
        return ServiceType.regularPioneer;
      case 3:
        return ServiceType.specialPioneer;
      default:
        return ServiceType.publisher;
    }
  }

  @override
  void write(BinaryWriter writer, ServiceType obj) {
    switch (obj) {
      case ServiceType.publisher:
        writer.writeByte(0);
        break;
      case ServiceType.auxiliaryPioneer:
        writer.writeByte(1);
        break;
      case ServiceType.regularPioneer:
        writer.writeByte(2);
        break;
      case ServiceType.specialPioneer:
        writer.writeByte(3);
        break;
    }
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ServiceTypeAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
