import 'package:hive/hive.dart';

part 'examination.g.dart';

@HiveType(typeId: 2)
class Examination extends HiveObject {
  @HiveField(0)
  DateTime date;

  @HiveField(1)
  double hours;

  @HiveField(2)
  String? notes;

  @HiveField(3)
  String id;

  Examination({
    required this.date,
    required this.hours,
    this.notes,
    String? id,
  }) : id = id ?? DateTime.now().millisecondsSinceEpoch.toString();
}

