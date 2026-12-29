import 'package:hive/hive.dart';

part 'user_settings.g.dart';

@HiveType(typeId: 4)
enum ServiceType {
  @HiveField(0)
  publisher,      // Возвещатель - Без нормы
  @HiveField(1)
  auxiliaryPioneer, // Подсобный пионер - 30 ч
  @HiveField(2)
  regularPioneer,   // Общий пионер - 50 ч
  @HiveField(3)
  specialPioneer,   // Специальный пионер - 100 ч
}

@HiveType(typeId: 5)
class UserSettings extends HiveObject {
  @HiveField(0)
  ServiceType serviceType;

  @HiveField(1)
  String? standWebsiteUrl;

  @HiveField(2)
  String? standUsername;

  @HiveField(3)
  String? standPassword;

  UserSettings({
    this.serviceType = ServiceType.publisher,
    this.standWebsiteUrl,
    this.standUsername,
    this.standPassword,
  });

  int? get monthlyHourGoal {
    switch (serviceType) {
      case ServiceType.publisher:
        return null; // Без нормы
      case ServiceType.auxiliaryPioneer:
        return 30;
      case ServiceType.regularPioneer:
        return 50;
      case ServiceType.specialPioneer:
        return 100;
    }
  }

  int? get yearlyHourGoal {
    switch (serviceType) {
      case ServiceType.publisher:
        return null; // Без нормы
      case ServiceType.auxiliaryPioneer:
        return null; // Без годовой нормы
      case ServiceType.regularPioneer:
        return 600; // 600 часов в год
      case ServiceType.specialPioneer:
        return 1200; // 1200 часов в год
    }
  }

  String get serviceTypeName {
    switch (serviceType) {
      case ServiceType.publisher:
        return 'Возвещатель';
      case ServiceType.auxiliaryPioneer:
        return 'Подсобный пионер';
      case ServiceType.regularPioneer:
        return 'Общий пионер';
      case ServiceType.specialPioneer:
        return 'Специальный пионер';
    }
  }
}

