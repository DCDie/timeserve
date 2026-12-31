/// Утилита для форматирования времени
class TimeFormatter {
  /// Конвертирует десятичные часы в формат "Ч:ММ" (например, 1.25 -> "1:15", 0.17 -> "0:10")
  ///
  /// Округляем сразу до целых минут и только потом делим на часы и минуты.
  /// Если считать часы через floor(), а минуты округлять отдельно, то
  /// 12.999 (накопленная сумма дробных часов) даёт "12:60" вместо "13:00".
  static String formatHoursToTime(double hours) {
    final sign = hours < 0 ? '-' : '';
    final totalMinutes = (hours.abs() * 60).round();
    final h = totalMinutes ~/ 60;
    final m = totalMinutes % 60;
    return '$sign$h:${m.toString().padLeft(2, '0')}';
  }

  /// Форматирует часы для отображения с текстом "часов"
  static String formatHoursWithLabel(double hours) {
    return '${formatHoursToTime(hours)} часов';
  }

  /// Парсит строку в формате "Ч:ММ" или десятичное число в часы.
  /// Возвращает null при неверном формате.
  static double? parseHoursInput(String? value) {
    if (value == null || value.isEmpty) return null;

    final trimmed = value.trim();
    if (trimmed.isEmpty) return null;

    final colonMatch = RegExp(r'^(\d+):(\d{1,2})$').firstMatch(trimmed);
    if (colonMatch != null) {
      final hours = int.tryParse(colonMatch.group(1)!);
      final minutes = int.tryParse(colonMatch.group(2)!);
      if (hours != null && minutes != null && hours >= 0 && minutes < 60) {
        return hours + (minutes / 60.0);
      }
    }

    final decimalValue = double.tryParse(trimmed.replaceAll(',', '.'));
    if (decimalValue != null &&
        decimalValue.isFinite &&
        decimalValue >= 0) {
      return decimalValue;
    }

    return null;
  }
}
