import 'package:hive/hive.dart';

part 'territory.g.dart';

@HiveType(typeId: 3)
class Territory extends HiveObject {
  @HiveField(0)
  String fieldNumber;

  @HiveField(1)
  String? postalCode;

  @HiveField(2)
  String? notes;

  @HiveField(3)
  List<String> photoPaths;

  @HiveField(4)
  String id;

  Territory({
    required this.fieldNumber,
    this.postalCode,
    this.notes,
    List<String>? photoPaths,
    String? id,
  }) : photoPaths = photoPaths ?? [],
        id = id ?? DateTime.now().millisecondsSinceEpoch.toString();
}

