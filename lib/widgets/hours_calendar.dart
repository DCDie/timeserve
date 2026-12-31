import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import '../models/hour_entry.dart';
import '../utils/status_colors.dart';
import '../utils/time_formatter.dart';
import 'ios_glass.dart';

/// Ячейки сетки календаря: хвост предыдущего месяца, добивающий первую
/// неделю до понедельника, затем все дни самого месяца.
///
/// `DateTime.weekday` — это пн=1 … вс=7, а колонки начинаются с
/// понедельника, поэтому смещение равно ровно `weekday - 1`. Прежний код
/// отдельным случаем переводил воскресенье в 0 вместо 6, и месяц,
/// начинающийся с воскресенья, съезжал на целую неделю: 1 ноября 2026
/// (вс) рисовалось под «Пн». Дни-добивки к тому же шли по убыванию
/// (31, 30, 29…) вместо естественного порядка.
List<DateTime> buildCalendarDays(DateTime month) {
  final leadingCells = DateTime(month.year, month.month, 1).weekday - 1;
  final daysInMonth = DateTime(month.year, month.month + 1, 0).day;

  return [
    for (var i = leadingCells; i > 0; i--)
      DateTime(month.year, month.month, 1 - i),
    for (var day = 1; day <= daysInMonth; day++)
      DateTime(month.year, month.month, day),
  ];
}

class HoursCalendar extends StatelessWidget {
  final List<HourEntry> hourEntries;
  final DateTime month;
  final DateTime selectedDay;
  final ValueChanged<DateTime> onMonthChanged;
  final ValueChanged<DateTime> onDaySelected;

  const HoursCalendar({
    super.key,
    required this.hourEntries,
    required this.month,
    required this.selectedDay,
    required this.onMonthChanged,
    required this.onDaySelected,
  });

  @override
  Widget build(BuildContext context) {
    final service = <DateTime, double>{};
    final credit = <DateTime, double>{};
    var monthService = 0.0;
    var monthCredit = 0.0;
    for (final entry in hourEntries) {
      final day = DateUtils.dateOnly(entry.date);
      service[day] = (service[day] ?? 0) + entry.hours;
      credit[day] = (credit[day] ?? 0) + entry.creditHours;
      if (day.year == month.year && day.month == month.month) {
        monthService += entry.hours;
        monthCredit += entry.creditHours;
      }
    }
    final days = buildCalendarDays(month);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    // Сетка растёт с системным шрифтом только до 1.3: дальше семь колонок
    // не помещаются. Полное значение читает TalkBack.
    final gridScaler = MediaQuery.textScalerOf(
      context,
    ).clamp(maxScaleFactor: 1.3);
    final small = theme.textTheme.bodySmall!.copyWith(
      color: colors.mutedText,
      letterSpacing: 0,
    );
    final time = TimeFormatter.formatHoursToTime;
    final title = DateFormat('LLLL y', 'ru').format(month);

    Widget dot(Color color) => Container(
      width: 6,
      height: 6,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );

    Widget cell(DateTime day) {
      // Пустые клетки до первого числа.
      if (day.month != month.month) return const SizedBox.shrink();
      final hours = service[day] ?? 0;
      final dayCredit = credit[day] ?? 0;
      final selected = DateUtils.isSameDay(day, selectedDay);
      final today = DateUtils.isSameDay(day, DateTime.now());
      final shape = RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: today && !selected
            ? BorderSide(color: colors.primary)
            : BorderSide.none,
      );
      return Semantics(
        button: true,
        selected: selected,
        label: [
          DateFormat('d MMMM', 'ru').format(day),
          if (hours > 0) 'служение ${time(hours)}',
          if (dayCredit > 0) 'ДХД ${time(dayCredit)}',
        ].join(', '),
        onTap: () => onDaySelected(day),
        excludeSemantics: true,
        child: Material(
          type: selected ? MaterialType.canvas : MaterialType.transparency,
          color: selected ? colors.primary : null,
          shape: shape,
          child: InkWell(
            customBorder: shape,
            onTap: () => onDaySelected(day),
            child: Stack(
              children: [
                Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Строка как под числом: число ровно в центре клетки.
                      Text('', textScaler: gridScaler, style: small),
                      Text(
                        '${day.day}',
                        textScaler: gridScaler,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: selected ? colors.onPrimary : colors.onSurface,
                        ),
                      ),
                      // Узкая ячейка: трёхзначные часы ужимаются.
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          hours > 0 ? time(hours) : '',
                          textScaler: gridScaler,
                          style: small.copyWith(
                            color: selected
                                ? colors.onPrimary
                                : colors.mutedText,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (dayCredit > 0)
                  Positioned(
                    top: 14,
                    right: 8,
                    child: dot(
                      selected ? colors.onPrimary : colors.successText,
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left),
                color: isIos ? colors.primary : null,
                tooltip: 'Предыдущий месяц',
                onPressed: () =>
                    onMonthChanged(DateTime(month.year, month.month - 1)),
              ),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '${title[0].toUpperCase()}${title.substring(1)}',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right),
                color: isIos ? colors.primary : null,
                tooltip: 'Следующий месяц',
                onPressed: () =>
                    onMonthChanged(DateTime(month.year, month.month + 1)),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Column(
            children: [
              Row(
                children: [
                  for (final day in const [
                    'Пн',
                    'Вт',
                    'Ср',
                    'Чт',
                    'Пт',
                    'Сб',
                    'Вс',
                  ])
                    Expanded(
                      child: Center(
                        child: Text(day, textScaler: gridScaler, style: small),
                      ),
                    ),
                ],
              ),
              GridView.builder(
                padding: EdgeInsets.zero,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  mainAxisExtent: gridScaler.scale(52) + 4,
                ),
                itemCount: days.length,
                itemBuilder: (context, index) => cell(days[index]),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: SizedBox(
            width: double.infinity,
            child: Wrap(
              spacing: 16,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    dot(colors.successText),
                    const SizedBox(width: 4),
                    Flexible(child: Text('есть ДХД', style: small)),
                  ],
                ),
                Text(
                  'Служение ${time(monthService)} · ДХД ${time(monthCredit)}',
                  style: small,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
