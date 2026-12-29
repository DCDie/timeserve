import 'package:hive/hive.dart';

part 'visit_record.g.dart';

@HiveType(typeId: 6)
class VisitRecord extends HiveObject {
  @HiveField(0)
  DateTime date;

  @HiveField(1)
  String? notes;

  @HiveField(2)
  String visitId; // ID посещения, к которому относится запись

  @HiveField(3)
  String id;

  VisitRecord({
    required this.date,
    required this.visitId,
    this.notes,
    String? id,
  }) : id = id ?? DateTime.now().millisecondsSinceEpoch.toString();
}

