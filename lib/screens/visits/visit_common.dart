import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../../models/visit.dart';
import '../../providers/territory_houses_provider.dart' show pluralRu;
import '../../widgets/status_label.dart';

VisitStatus visitStatus(Visit v) => v.isStudy
    ? VisitStatus.study
    : v.isReturnVisit
    ? VisitStatus.repeat
    : VisitStatus.firstTalk;

/// Календарных дней от [from] до [to]; через UTC, чтобы перевод часов не мешал.
int daysBetween(DateTime from, DateTime to) => DateTime.utc(
  to.year,
  to.month,
  to.day,
).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

/// «21 декабря», для другого года — с годом.
String dayLabel(DateTime d) => DateFormat(
  d.year == DateTime.now().year ? 'd MMMM' : 'd MMMM y',
  'ru',
).format(d);

String agoLabel(DateTime d) {
  final n = daysBetween(d, DateTime.now());
  if (n == 0) return 'сегодня';
  if (n == 1) return 'вчера';
  if (n > 1 && n <= 7) return '$n ${pluralRu(n, 'день', 'дня', 'дней')} назад';
  return dayLabel(d);
}

bool isUpcoming(DateTime? meeting) =>
    meeting != null && daysBetween(DateTime.now(), meeting) >= 0;

String meetingLabel(DateTime meeting) => isUpcoming(meeting)
    ? 'Встреча ${dayLabel(meeting)}'
    : 'Встреча была ${dayLabel(meeting)}';

/// «Через неделю», «Другой день» и «Убрать» для даты следующей встречи.
class MeetingChips extends StatelessWidget {
  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;

  const MeetingChips({super.key, required this.value, required this.onChanged});

  Future<void> _pick(BuildContext context, DateTime today) async {
    final current = value;
    final picked = await showDatePicker(
      context: context,
      initialDate: current != null && current.isAfter(today) ? current : today,
      firstDate: today,
      lastDate: DateTime(today.year + 5),
    );
    if (picked != null) onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    final today = DateUtils.dateOnly(DateTime.now());
    final week = DateTime(today.year, today.month, today.day + 7);
    final isWeek = DateUtils.isSameDay(value, week);
    return Wrap(
      spacing: 8,
      children: [
        ChoiceChip(
          label: const Text('Через неделю'),
          selected: isWeek,
          onSelected: (_) => onChanged(week),
        ),
        ChoiceChip(
          label: const Text('Другой день'),
          selected: value != null && !isWeek,
          onSelected: (_) => _pick(context, today),
        ),
        if (value != null)
          TextButton(
            onPressed: () => onChanged(null),
            child: const Text('Убрать'),
          ),
      ],
    );
  }
}

/// Строка сегментированной группы Material 3: зазор 2, снаружи 16, внутри 4.
class GroupTile extends StatelessWidget {
  final Widget child;
  final bool first;
  final bool last;

  const GroupTile({
    super.key,
    required this.child,
    this.first = false,
    this.last = false,
  });

  @override
  Widget build(BuildContext context) {
    Radius radius(bool outer) => Radius.circular(outer ? 16 : 4);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 2),
      child: Material(
        color: Theme.of(context).colorScheme.surfaceContainer,
        borderRadius: BorderRadius.vertical(
          top: radius(first),
          bottom: radius(last),
        ),
        clipBehavior: Clip.antiAlias,
        child: child,
      ),
    );
  }
}
