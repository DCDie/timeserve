import 'package:hive/hive.dart';

part 'territory_record.g.dart';

@HiveType(typeId: 8)
class TerritoryRecord extends HiveObject {
  @HiveField(0)
  DateTime date;

  @HiveField(1)
  String? notes;

  @HiveField(2)
  String territoryId; // ID участка, к которому относится запись

  @HiveField(3)
  String id;

  TerritoryRecord({
    required this.date,
    required this.territoryId,
    this.notes,
    String? id,
  }) : id = id ?? DateTime.now().millisecondsSinceEpoch.toString();
}

