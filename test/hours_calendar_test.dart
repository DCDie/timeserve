import 'package:e_stand_assistant/widgets/hours_calendar.dart';
import 'package:flutter_test/flutter_test.dart';

/// Колонки сетки идут с понедельника: индекс 0 — Пн, индекс 6 — Вс.
int _columnOf(List<DateTime> days, DateTime day) =>
    days.indexWhere((d) => d == day) % 7;

void main() {
  group('buildCalendarDays', () {
    test('месяц, начинающийся с воскресенья, не съезжает на неделю', () {
      // Регрессия: 1 ноября 2026 — воскресенье, но воскресенье
      // переводилось в колонку 0, и число вставало под «Пн».
      final days = buildCalendarDays(DateTime(2026, 11));
      expect(_columnOf(days, DateTime(2026, 11, 1)), 6);
    });

    test('первое число всегда попадает в свою колонку', () {
      for (var year = 2024; year <= 2030; year++) {
        for (var month = 1; month <= 12; month++) {
          final first = DateTime(year, month, 1);
          final days = buildCalendarDays(DateTime(year, month));
          expect(
            _columnOf(days, first),
            first.weekday - 1,
            reason: 'сломалось на $year-$month',
          );
        }
      }
    });

    test('каждый день месяца стоит в колонке своего дня недели', () {
      final days = buildCalendarDays(DateTime(2026, 11));
      for (final day in days.where((d) => d.month == 11)) {
        expect(_columnOf(days, day), day.weekday - 1, reason: 'день $day');
      }
    });

    test('дни-добивки идут по возрастанию и принадлежат прошлому месяцу', () {
      // Август 2026 начинается в субботу → пять ячеек: 27…31 июля.
      final days = buildCalendarDays(DateTime(2026, 8));
      final leading = days.takeWhile((d) => d.month != 8).toList();
      expect(leading.map((d) => d.day).toList(), [27, 28, 29, 30, 31]);
      expect(days[5], DateTime(2026, 8, 1));
    });

    test('месяц, начинающийся с понедельника, идёт без добивок', () {
      // 1 июня 2026 — понедельник.
      final days = buildCalendarDays(DateTime(2026, 6));
      expect(days.first, DateTime(2026, 6, 1));
    });

    test('содержит все дни месяца и ничего лишнего', () {
      final days = buildCalendarDays(DateTime(2026, 2));
      final own = days.where((d) => d.month == 2).toList();
      expect(own.length, 28);
      expect(own.first.day, 1);
      expect(own.last.day, 28);
    });
  });
}
