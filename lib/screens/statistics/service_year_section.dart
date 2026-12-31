import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../providers/hours_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/visits_provider.dart';
import '../../utils/time_formatter.dart';
import '../../widgets/ios_glass.dart';
import '../../widgets/row_group.dart';
import '../../widgets/section_header.dart';

/// Текущий служебный год: итоги, нужный темп и столбики по месяцам.
class ServiceYearSection extends StatelessWidget {
  final DateTime selectedMonth;
  final ValueChanged<DateTime> onMonthSelected;

  const ServiceYearSection({
    super.key,
    required this.selectedMonth,
    required this.onMonthSelected,
  });

  @override
  Widget build(BuildContext context) {
    final hours = context.watch<HoursProvider>();
    final visits = context.watch<VisitsProvider>();
    final settings = context.watch<SettingsProvider>();
    final colors = Theme.of(context).colorScheme;
    final muted = TextStyle(color: colors.onSurfaceVariant);
    final time = TimeFormatter.formatHoursToTime;
    final monthGoal = settings.monthlyHourGoal;
    final yearGoal = settings.yearlyHourGoal;
    final period = hours.currentServiceYearPeriod;
    final date = DateFormat('d MMMM yyyy', 'ru');

    final months = [
      for (var i = 0; i < 12; i++)
        DateTime(period.start.year, period.start.month + i),
    ];
    // Без нормы потолка нет: показываем всё записанное.
    final values = [
      for (final m in months)
        monthGoal != null
            ? hours.getHoursForMonth(m.year, m.month)
            : hours.getRegularEntryHoursForMonth(m.year, m.month) +
                  visits.getCreditHoursForMonth(m.year, m.month),
    ];
    final done = monthGoal != null
        ? hours.currentYearHours
        : values.fold(0.0, (a, b) => a + b);

    final now = DateTime.now();
    final passed =
        (now.year - period.start.year) * 12 + now.month - period.start.month;
    // Темп: прошлые месяцы против доли года; начатый месяц не считается.
    bool onPace() {
      final total = period.end.difference(period.start).inDays;
      final prior = DateTime(
        now.year,
        now.month,
      ).difference(period.start).inDays.clamp(0, total);
      return done - hours.getHoursForMonth(now.year, now.month) >=
          yearGoal! * prior / total;
    }

    final body = <Widget>[
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${date.format(period.start)} – ${date.format(period.end)}',
              style: muted,
            ),
            Text(
              yearGoal != null
                  ? 'В норму ${time(done)} из ${time(yearGoal.toDouble())}'
                  : monthGoal != null
                  ? 'В норму ${time(done)}'
                  : 'Всего записано ${time(done)}',
            ),
            Text('Часы служения ${time(hours.currentServiceYearRegularHours)}'),
            if (yearGoal != null)
              if (done >= yearGoal)
                const Text('Норма года выполнена')
              else ...[
                Text(
                  // Вверх до минуты: иначе к августу не хватит.
                  'Нужно ещё ${time(((yearGoal - done) * 60 / (12 - passed).clamp(1, 12)).ceil() / 60)} '
                  'в месяц до августа',
                  style: muted,
                ),
                Text(
                  onPace() ? 'Идёте в темпе года' : 'Отстаёте от темпа года',
                  style: muted,
                ),
              ],
          ],
        ),
      ),
      _Chart(
        months: months,
        values: values,
        goal: monthGoal,
        selected: selectedMonth,
        onSelected: onMonthSelected,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader('Служебный год'),
        if (isIos)
          IosCard(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: body,
            ),
          )
        else
          ...body,
      ],
    );
  }
}

class _Chart extends StatelessWidget {
  static const _height = 144.0;
  static const _labelHeight = 20.0;

  final List<DateTime> months;
  final List<double> values;
  final int? goal;
  final DateTime selected;
  final ValueChanged<DateTime> onSelected;

  const _Chart({
    required this.months,
    required this.values,
    required this.goal,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final time = TimeFormatter.formatHoursToTime;
    final max =
        values.fold((goal ?? 1).toDouble(), (a, b) => a > b ? a : b) * 1.15;
    final small = theme.textTheme.labelSmall!;

    Widget bar(int i) {
      final month = months[i];
      final value = values[i];
      final isSelected =
          month.year == selected.year && month.month == selected.month;
      final name = DateFormat('LLLL yyyy', 'ru').format(month);
      final norm = goal == null
          ? ''
          : ' из ${time(goal!.toDouble())}'
                '${value >= goal! ? ', норма выполнена' : ''}';
      return Expanded(
        child: Semantics(
          button: true,
          selected: isSelected,
          label: '$name: ${time(value)}$norm',
          excludeSemantics: true,
          onTap: () => onSelected(month),
          child: InkWell(
            onTap: () => onSelected(month),
            child: Column(
              children: [
                Expanded(
                  child: FractionallySizedBox(
                    alignment: Alignment.bottomCenter,
                    heightFactor: (value / max).clamp(0.0, 1.0),
                    widthFactor: 0.6,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: isSelected
                            ? colors.primary
                            : colors.secondaryContainer,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(4),
                        ),
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  height: _labelHeight,
                  width: double.infinity,
                  // Иначе на 320 px подписи слипаются.
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        DateFormat('LLL', 'ru').format(month).substring(0, 3),
                        // Выбранный месяц отличается не только цветом.
                        style: small.copyWith(
                          decoration: isSelected
                              ? TextDecoration.underline
                              : null,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      height: _height,
      margin: const EdgeInsets.fromLTRB(16, 24, 16, 0),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [for (var i = 0; i < months.length; i++) bar(i)],
            ),
          ),
          if (goal != null)
            Positioned(
              left: 0,
              right: 0,
              bottom: _labelHeight + (_height - _labelHeight) * goal! / max,
              child: IgnorePointer(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text('норма $goal', style: small),
                    Container(height: 1, color: colors.outline),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
