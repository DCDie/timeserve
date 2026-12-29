import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/hour_entry.dart';
import '../utils/status_colors.dart';
import '../utils/time_formatter.dart';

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

class HoursCalendar extends StatefulWidget {
  final List<HourEntry> hourEntries;
  final ValueChanged<DateTime>? onMonthChanged;
  final ValueChanged<DateTime>? onDaySelected;
  final DateTime? initialMonth;
  final DateTime? selectedDay;

  /// Часы выбранного месяца, идущие в отчёт (с потолком 55 для ДХД).
  final double? reportHours;

  const HoursCalendar({
    super.key,
    required this.hourEntries,
    this.onMonthChanged,
    this.onDaySelected,
    this.initialMonth,
    this.selectedDay,
    this.reportHours,
  });

  @override
  State<HoursCalendar> createState() => _HoursCalendarState();
}

class _HoursCalendarState extends State<HoursCalendar> {
  late DateTime _selectedMonth;
  
  @override
  void initState() {
    super.initState();
    _selectedMonth = widget.initialMonth ?? DateTime.now();
  }
  
  @override
  void didUpdateWidget(HoursCalendar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialMonth != null && 
        (widget.initialMonth!.year != _selectedMonth.year || 
         widget.initialMonth!.month != _selectedMonth.month)) {
      _selectedMonth = widget.initialMonth!;
    }
  }

  Map<DateTime, double> _getHoursByDay() {
    final Map<DateTime, double> hoursByDay = {};

    for (var entry in widget.hourEntries) {
      final day = DateTime(entry.date.year, entry.date.month, entry.date.day);
      hoursByDay[day] =
          (hoursByDay[day] ?? 0.0) + entry.hours + entry.creditHours;
    }

    return hoursByDay;
  }

  Map<DateTime, double> _getCreditHoursByDay() {
    final Map<DateTime, double> creditByDay = {};

    for (var entry in widget.hourEntries) {
      if (entry.creditHours <= 0) continue;
      final day = DateTime(entry.date.year, entry.date.month, entry.date.day);
      creditByDay[day] = (creditByDay[day] ?? 0.0) + entry.creditHours;
    }

    return creditByDay;
  }

  List<DateTime> _getDaysInMonth(DateTime month) => buildCalendarDays(month);

  double _getTotalHoursForMonth(DateTime month) {
    return widget.hourEntries
        .where((e) => e.date.year == month.year && e.date.month == month.month)
        .fold(0.0, (sum, entry) => sum + entry.hours + entry.creditHours);
  }

  void _previousMonth() {
    setState(() {
      _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month - 1);
      widget.onMonthChanged?.call(_selectedMonth);
    });
  }

  void _nextMonth() {
    setState(() {
      _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month + 1);
      widget.onMonthChanged?.call(_selectedMonth);
    });
  }

  String _capitalizeFirst(String text) {
    if (text.isEmpty) return text;
    return text[0].toUpperCase() + text.substring(1);
  }

  @override
  Widget build(BuildContext context) {
    final hoursByDay = _getHoursByDay();
    final creditByDay = _getCreditHoursByDay();
    final days = _getDaysInMonth(_selectedMonth);
    final totalHours = _getTotalHoursForMonth(_selectedMonth);
    final now = DateTime.now();
    final colorScheme = Theme.of(context).colorScheme;
    // Сетка растёт с системным шрифтом только до 1.3: дальше семь колонок
    // не помещаются. Полное значение читает VoiceOver.
    final gridScaler = MediaQuery.textScalerOf(
      context,
    ).clamp(maxScaleFactor: 1.3);
    final reportHours = widget.reportHours;
    final capped =
        reportHours != null &&
        TimeFormatter.formatHoursToTime(reportHours) !=
            TimeFormatter.formatHoursToTime(totalHours);

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16.0),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 16),
      decoration: BoxDecoration(
        color: colorScheme.fieldFill,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: colorScheme.shadow.withValues(alpha: 0.05),
            spreadRadius: 1,
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          // Month header with navigation
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left),
                tooltip: 'Предыдущий месяц',
                onPressed: _previousMonth,
              ),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    _capitalizeFirst(
                      DateFormat.yMMMM('ru').format(_selectedMonth),
                    ),
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right),
                tooltip: 'Следующий месяц',
                onPressed: _nextMonth,
              ),
            ],
          ),
          
          const SizedBox(height: 16),
          
          // Weekday headers
          Row(
            children: ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс']
                .map((day) => Expanded(
                      child: Center(
                        child: Text(
                          day,
                          textScaler: gridScaler,
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: colorScheme.mutedText,
                              ),
                        ),
                      ),
                    ))
                .toList(),
          ),
          
          const SizedBox(height: 8),
          
          // Calendar grid
          GridView.builder(
            padding: EdgeInsets.zero,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              // Три строки (число, часы, ДХД) плюс рамка.
              mainAxisExtent: gridScaler.scale(45) + 8,
              crossAxisSpacing: 2,
              mainAxisSpacing: 4,
            ),
            itemCount: days.length,
            itemBuilder: (context, index) {
              final day = days[index];
              final isCurrentMonthDay = day.month == _selectedMonth.month;
              final isToday = isCurrentMonthDay &&
                  day.year == now.year &&
                  day.month == now.month &&
                  day.day == now.day;
              
              final dayKey = DateTime(day.year, day.month, day.day);
              final hours = hoursByDay[dayKey] ?? 0.0;
              final hasHours = hours > 0;
              final dayCredit = creditByDay[dayKey] ?? 0.0;
              final hasCredit = dayCredit > 0;
              
              // Check if this day is selected
              final isSelected = widget.selectedDay != null &&
                  dayKey.year == widget.selectedDay!.year &&
                  dayKey.month == widget.selectedDay!.month &&
                  dayKey.day == widget.selectedDay!.day;

              final cell = Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: isCurrentMonthDay
                      ? () {
                          widget.onDaySelected?.call(dayKey);
                        }
                      : null,
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    decoration: BoxDecoration(
                      color: isSelected
                          ? Theme.of(context).colorScheme.primaryContainer
                          : (isToday
                              ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.1)
                              : Colors.transparent),
                      borderRadius: BorderRadius.circular(8),
                      border: isSelected
                          ? Border.all(
                              color: Theme.of(context).colorScheme.primary,
                              width: 2,
                            )
                          : (isToday
                              ? Border.all(
                                  color: Theme.of(context).colorScheme.primary,
                                  width: 2,
                                )
                              : null),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          day.day.toString(),
                          textScaler: gridScaler,
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: isCurrentMonthDay
                                    ? (isSelected
                                        ? colorScheme.onPrimaryContainer
                                        : (isToday
                                            ? colorScheme.primary
                                            : colorScheme.onSurface))
                                    : colorScheme.outlineVariant,
                                fontWeight: (isSelected || isToday) ? FontWeight.bold : FontWeight.normal,
                              ),
                        ),
                        if (hasHours && isCurrentMonthDay)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            // Узкая ячейка: трёхзначные часы ужимаются.
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                TimeFormatter.formatHoursToTime(hours),
                                textScaler: gridScaler,
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(
                                      color: isSelected
                                          ? colorScheme.onPrimaryContainer
                                          : colorScheme.primary,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 11,
                                      letterSpacing: 0,
                                    ),
                              ),
                            ),
                          ),
                        if (hasCredit && isCurrentMonthDay)
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              'ДХД',
                              textScaler: gridScaler,
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(
                                    color: isSelected
                                        ? colorScheme.onPrimaryContainer
                                        : colorScheme.successText,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 10,
                                    letterSpacing: 0,
                                  ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              );

              if (!isCurrentMonthDay) return ExcludeSemantics(child: cell);
              return Semantics(
                button: true,
                selected: isSelected,
                label: [
                  DateFormat('d MMMM', 'ru').format(day),
                  if (hasHours) TimeFormatter.formatHoursToTime(hours),
                  if (hasCredit)
                    'ДХД ${TimeFormatter.formatHoursToTime(dayCredit)}',
                ].join(', '),
                onTap: () => widget.onDaySelected?.call(dayKey),
                excludeSemantics: true,
                child: cell,
              );
            },
          ),
          
          const SizedBox(height: 16),
          
          // Month total
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.access_time,
                  size: 16,
                  color: colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'Записано за месяц: ${TimeFormatter.formatHoursToTime(totalHours)}',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                ),
              ],
            ),
          ),
          if (capped) ...[
            const SizedBox(height: 8),
            Text(
              'В отчёт часы с ДХД идут не больше 55 за месяц.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colorScheme.mutedText,
                  ),
            ),
          ],
        ],
      ),
    );
  }
}
