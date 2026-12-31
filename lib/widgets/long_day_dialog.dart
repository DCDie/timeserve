import 'package:material_ui/material_ui.dart';

import '../utils/time_formatter.dart';
import 'app_dialog.dart';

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
    builder: (ctx) => AppDialog(
      title:
          'Записать ${TimeFormatter.formatHoursToTime(longest)} за один день?',
      actions: [
        DialogAction('Записать', () => Navigator.pop(ctx, true)),
        DialogAction(
          'Исправить',
          () => Navigator.pop(ctx, false),
          primary: true,
        ),
      ],
    ),
  );
  return confirmed == true;
}
