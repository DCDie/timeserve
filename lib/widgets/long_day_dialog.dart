import 'package:material_ui/material_ui.dart';

import '../utils/time_formatter.dart';

/// Больше суток за один день — обычно опечатка («115» вместо «1:15»), но
/// бывает и сумма за несколько дней, поэтому спрашиваем, а не запрещаем.
Future<bool> confirmLongDay(
  BuildContext context,
  double hours,
  double creditHours,
) async {
  final longest = hours > creditHours ? hours : creditHours;
  if (longest <= 24) return true;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(
        'Записать ${TimeFormatter.formatHoursToTime(longest)} за один день?',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Записать'),
        ),
        FilledButton(
          autofocus: true,
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Исправить'),
        ),
      ],
    ),
  );
  return confirmed == true;
}
