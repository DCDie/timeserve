import 'package:intl/intl.dart';

import '../models/user_settings.dart';
import 'time_formatter.dart';

/// Текст отчёта за месяц; null — отправлять нечего (одно примечание — не отчёт).
String? monthReportText({
  required DateTime month,
  required ServiceType serviceType,
  required double regularHours,
  required double creditHours,
  required int studies,
  required String note,
}) {
  if (regularHours == 0 && creditHours == 0 && studies == 0) return null;
  final time = TimeFormatter.formatHoursToTime;
  final comment = [
    if (creditHours > 0) 'ДХД ${time(creditHours)}',
    if (note.trim().isNotEmpty) note.trim(),
  ].join('. ');
  return [
    'Отчёт за ${DateFormat('LLLL yyyy', 'ru').format(month)}',
    // Возвещатели часы не сдают.
    if (serviceType == ServiceType.publisher)
      'Участие в служении: да'
    else
      'Часы: ${time(regularHours)}',
    'Изучения: $studies',
    if (comment.isNotEmpty) 'Примечание: $comment',
  ].join('\n');
}
