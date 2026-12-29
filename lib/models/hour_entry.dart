import 'package:hive/hive.dart';

part 'hour_entry.g.dart';

@HiveType(typeId: 9)
class HourEntry extends HiveObject {
  @HiveField(0)
  DateTime date;

  @HiveField(1)
  double hours;

  @HiveField(2)
  String? examinationId;

  @HiveField(3)
  String? notes;

  @HiveField(4)
  String id;

  @HiveField(5)
  int video;

  @HiveField(6)
  int books;

  @HiveField(7)
  int journals;

  @HiveField(8)
  int brochures;

  @HiveField(9)
  int booklets;

  @HiveField(10)
  int invitations;

  @HiveField(11)
  double creditHours;

  HourEntry({
    required this.date,
    required this.hours,
    this.examinationId,
    this.notes,
    String? id,
    this.video = 0,
    this.books = 0,
    this.journals = 0,
    this.brochures = 0,
    this.booklets = 0,
    this.invitations = 0,
    this.creditHours = 0.0,
  }) : id = id ?? DateTime.now().millisecondsSinceEpoch.toString();
}

