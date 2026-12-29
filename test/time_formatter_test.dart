import 'package:flutter_test/flutter_test.dart';
import 'package:e_stand_assistant/utils/time_formatter.dart';

void main() {
  group('formatHoursToTime', () {
    test('никогда не печатает 60 минут', () {
      // Регрессия: сумма дробных часов даёт 12.9999…, и раздельный
      // floor() для часов + round() для минут показывал "12:60".
      expect(TimeFormatter.formatHoursToTime(12.999999), '13:00');
      expect(TimeFormatter.formatHoursToTime(0.9999), '1:00');
      expect(TimeFormatter.formatHoursToTime(54.99999), '55:00');
    });

    test('ни один результат не содержит минут больше 59', () {
      for (var minute = 0; minute <= 60 * 60; minute++) {
        final label = TimeFormatter.formatHoursToTime(minute / 60.0);
        final minutes = int.parse(label.split(':')[1]);
        expect(minutes, lessThan(60), reason: 'сломалось на $label');
      }
    });

    test('обычные значения', () {
      expect(TimeFormatter.formatHoursToTime(0), '0:00');
      expect(TimeFormatter.formatHoursToTime(1.25), '1:15');
      expect(TimeFormatter.formatHoursToTime(5.8), '5:48');
      expect(TimeFormatter.formatHoursToTime(0.17), '0:10');
      expect(TimeFormatter.formatHoursToTime(50), '50:00');
    });

    test('отрицательные значения не ломают разряды', () {
      expect(TimeFormatter.formatHoursToTime(-1.5), '-1:30');
    });
  });

  group('parseHoursInput принимает то, что печатает formatHoursToTime', () {
    test('круговой обход для дробных часов', () {
      for (final hours in [0.17, 1.25, 5.8, 12.999999, 54.99999]) {
        final label = TimeFormatter.formatHoursToTime(hours);
        expect(
          TimeFormatter.parseHoursInput(label),
          isNotNull,
          reason: '"$label" должен парситься обратно',
        );
      }
    });
  });
}
