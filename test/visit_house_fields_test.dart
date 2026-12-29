import 'package:e_stand_assistant/models/visit.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Visit house-link fields', () {
    test('manual visit keeps house-related fields null by default', () {
      final visit = Visit(date: DateTime(2026, 3, 31), personName: 'John Doe');

      expect(visit.houseId, isNull);
      expect(visit.territoryId, isNull);
      expect(visit.territoryFieldNumberSnapshot, isNull);
      expect(visit.houseLabelSnapshot, isNull);
      expect(visit.visitSource, isNull);
    });

    test('house visit stores link and snapshot fields', () {
      final visit = Visit(
        date: DateTime(2026, 3, 31),
        personName: 'Участок 12 / Дом 4',
        houseId: 'house-4',
        territoryId: 'territory-12',
        territoryFieldNumberSnapshot: '12',
        houseLabelSnapshot: 'Дом 4',
        visitSource: VisitSource.house,
      );

      expect(visit.houseId, 'house-4');
      expect(visit.territoryId, 'territory-12');
      expect(visit.territoryFieldNumberSnapshot, '12');
      expect(visit.houseLabelSnapshot, 'Дом 4');
      expect(visit.visitSource, VisitSource.house);
    });
  });
}
