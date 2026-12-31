import 'package:hive/hive.dart';

part 'visit.g.dart';

@HiveType(typeId: 10)
enum VisitSource {
  @HiveField(0)
  manual,
  @HiveField(1)
  house,
}

@HiveType(typeId: 7)
class Visit extends HiveObject {
  @HiveField(0)
  DateTime date;

  @HiveField(1)
  String personName;

  @HiveField(2)
  String? notes;

  @HiveField(3)
  bool isReturnVisit;

  @HiveField(4)
  bool isStudy;

  @HiveField(5)
  String id;

  @HiveField(6)
  String? houseId;

  @HiveField(7)
  String? territoryId;

  @HiveField(8)
  String? territoryFieldNumberSnapshot;

  @HiveField(9)
  String? houseLabelSnapshot;

  @HiveField(10)
  VisitSource? visitSource;

  @HiveField(11)
  String? phone;

  @HiveField(12)
  DateTime? nextMeeting;

  Visit({
    required this.date,
    required this.personName,
    this.notes,
    this.isReturnVisit = false,
    this.isStudy = false,
    this.houseId,
    this.territoryId,
    this.territoryFieldNumberSnapshot,
    this.houseLabelSnapshot,
    this.visitSource,
    this.phone,
    this.nextMeeting,
    String? id,
  }) : id = id ?? DateTime.now().millisecondsSinceEpoch.toString();
}
