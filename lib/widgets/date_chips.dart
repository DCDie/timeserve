import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

/// При крупном шрифте сетка календаря обрезает числа до первой цифры.
Widget clampedPicker(BuildContext context, Widget? child) =>
    MediaQuery.withClampedTextScaling(maxScaleFactor: 1.3, child: child!);

/// «Сегодня», «Вчера», «Другой день» и выбранная дата словами под ними.
class DateChips extends StatelessWidget {
  final DateTime value;

  /// Всегда получает дату без времени.
  final ValueChanged<DateTime> onChanged;

  const DateChips({super.key, required this.value, required this.onChanged});

  Future<void> _pick(BuildContext context, DateTime today) async {
    final first = DateTime(2020);
    final date = DateUtils.dateOnly(value);
    final picked = await showDatePicker(
      context: context,
      initialDate: date.isBefore(first)
          ? first
          : date.isAfter(today)
          ? today
          : date,
      firstDate: first,
      lastDate: today,
      builder: clampedPicker,
    );
    if (picked != null) onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    final today = DateUtils.dateOnly(DateTime.now());
    // Не subtract(Duration): в день перевода часов сутки не 24 часа.
    final yesterday = DateTime(today.year, today.month, today.day - 1);
    final isToday = DateUtils.isSameDay(value, today);
    final isYesterday = DateUtils.isSameDay(value, yesterday);
    final text = DateFormat(
      value.year == today.year ? 'EEEE, d MMMM' : 'EEEE, d MMMM y',
      'ru',
    ).format(value);

    Widget chip(String label, bool selected, VoidCallback onTap) => ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          children: [
            chip('Сегодня', isToday, () => onChanged(today)),
            chip('Вчера', isYesterday, () => onChanged(yesterday)),
            chip(
              'Другой день',
              !isToday && !isYesterday,
              () => _pick(context, today),
            ),
          ],
        ),
        Text(
          '${text[0].toUpperCase()}${text.substring(1)}',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
