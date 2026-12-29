import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../models/hour_entry.dart';
import '../../providers/hours_provider.dart';
import '../../providers/visits_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/custom_app_bar.dart';
import '../../widgets/stat_card.dart';
import '../../utils/time_formatter.dart';
import '../home/home_screen.dart';
import '../hours/add_hours_screen.dart';

class StatisticsScreen extends StatefulWidget {
  const StatisticsScreen({super.key});

  @override
  State<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends State<StatisticsScreen> {
  final ScrollController _scrollController = ScrollController();

  String _formatMonthLabel(DateTime month) {
    final rawLabel = DateFormat('LLLL yyyy', 'ru').format(month);
    return rawLabel[0].toUpperCase() + rawLabel.substring(1);
  }

  void _changeMonth(int delta) {
    final hoursProvider = context.read<HoursProvider>();
    final visitsProvider = context.read<VisitsProvider>();
    final currentMonth = visitsProvider.selectedMonth;
    final targetMonth = DateTime(currentMonth.year, currentMonth.month + delta);
    hoursProvider.setSelectedMonth(targetMonth);
    visitsProvider.setSelectedMonth(targetMonth);
  }


  @override
  void initState() {
    super.initState();
    // Refresh data when screen appears
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<HoursProvider>().loadHourEntries();
      context.read<VisitsProvider>().loadVisits();
      // Scroll to top to show yearly statistics
      _scrollController.jumpTo(0);
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Без явного leading: экран работает и как вкладка «Статистика»
      // (возвращаться некуда — стрелки нет), и как пушнутый маршрут из
      // «Ещё», где AppBar сам подставит кнопку «назад».
      appBar: const CustomAppBar(title: 'Статистика', showLogo: false),
      body: Consumer3<HoursProvider, VisitsProvider, SettingsProvider>(
        builder: (context, hoursProvider, visitsProvider, settingsProvider, child) {
          // Yearly statistics
          final currentYearHours = hoursProvider.currentYearHours;
          final yearlyGoalHours = settingsProvider.yearlyHourGoal;
          final serviceYearPeriod = hoursProvider.currentServiceYearPeriod;
          final serviceYearLabel =
              '${DateFormat('dd.MM.yyyy').format(serviceYearPeriod.start)}–${DateFormat('dd.MM.yyyy').format(serviceYearPeriod.end)}';

          // Monthly statistics
          final currentHours = hoursProvider.currentMonthHours;
          final goalHours = settingsProvider.monthlyHourGoal;
          final studies = visitsProvider.currentMonthStudies;
          final hourCredit = visitsProvider.currentMonthHourCredit;
          final note = visitsProvider.currentMonthNote;
          final selectedMonth = visitsProvider.selectedMonth;
          final monthLabel = _formatMonthLabel(selectedMonth);
          final monthEntries = hoursProvider.getEntriesForMonth(
            selectedMonth.year,
            selectedMonth.month,
          );

          // Yearly hours display — green if already met OR if the user is
          // on pace to reach the goal by the end of the service year.
          // Pace calculation deliberately EXCLUDES the current calendar
          // month so a partially-completed month doesn't make the card
          // look behind when it isn't.
          String yearlyHoursDisplay;
          Color? yearlyHoursColor;
          if (yearlyGoalHours == null) {
            yearlyHoursDisplay = TimeFormatter.formatHoursWithLabel(
              currentYearHours,
            );
            yearlyHoursColor = null;
          } else {
            final remaining = yearlyGoalHours - currentYearHours;
            yearlyHoursDisplay =
                '${TimeFormatter.formatHoursToTime(currentYearHours)} / ${TimeFormatter.formatHoursToTime(yearlyGoalHours.toDouble())}';
            if (remaining <= 0) {
              yearlyHoursDisplay += ' (норма выполнена)';
              yearlyHoursColor = Colors.green;
            } else {
              yearlyHoursDisplay +=
                  ' (осталось ${TimeFormatter.formatHoursToTime(remaining.toDouble())})';
              final now = DateTime.now();
              final firstOfCurrentMonth = DateTime(now.year, now.month, 1);
              final totalDays = serviceYearPeriod.end
                  .difference(serviceYearPeriod.start)
                  .inDays;
              final daysThroughPriorMonths =
                  firstOfCurrentMonth.isAfter(serviceYearPeriod.start)
                  ? firstOfCurrentMonth
                        .difference(serviceYearPeriod.start)
                        .inDays
                  : 0;
              final currentCalendarMonthHours = hoursProvider.getHoursForMonth(
                now.year,
                now.month,
              );
              final hoursThroughPriorMonths =
                  currentYearHours - currentCalendarMonthHours;
              final expectedThroughPriorMonths = totalDays > 0
                  ? yearlyGoalHours * (daysThroughPriorMonths / totalDays)
                  : 0;
              final onPace =
                  hoursThroughPriorMonths >= expectedThroughPriorMonths;
              yearlyHoursColor = onPace ? Colors.green : Colors.orange;
            }
          }

          // Monthly hours display
          String hoursDisplay;
          Color? hoursColor;
          if (goalHours == null) {
            hoursDisplay = TimeFormatter.formatHoursWithLabel(currentHours);
            hoursColor = null;
          } else {
            final remaining = goalHours - currentHours;
            hoursDisplay =
                '${TimeFormatter.formatHoursToTime(currentHours)} / ${TimeFormatter.formatHoursToTime(goalHours.toDouble())}';
            if (remaining > 0) {
              hoursDisplay +=
                  ' (осталось ${TimeFormatter.formatHoursToTime(remaining.toDouble())})';
              hoursColor = Colors.orange;
            } else {
              hoursDisplay += ' (норма выполнена)';
              hoursColor = Colors.green;
            }
          }

          return ListView(
            controller: _scrollController,
            padding: const EdgeInsets.all(16),
            children: [
              // Yearly statistics section
              Text(
                'ЗА ГОД',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: Colors.grey.shade600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                serviceYearLabel,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: Colors.grey.shade600),
              ),
              const SizedBox(height: 16),

              // Yearly Hours (capped total)
              StatCard(
                icon: Icons.access_time,
                label: 'Часы',
                value: yearlyHoursDisplay,
                iconColor:
                    yearlyHoursColor ?? Theme.of(context).colorScheme.primary,
                backgroundColor: yearlyHoursColor?.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              const Divider(),

              // Yearly raw regular hours (sum of HourEntry.hours, no cap,
              // no DHD). Lets the user see how much of the capped total
              // above is their own real working time.
              StatCard(
                icon: Icons.timelapse_outlined,
                label: 'Часы в служении',
                value: TimeFormatter.formatHoursToTime(
                  hoursProvider.currentServiceYearRegularHours,
                ),
              ),
              const Divider(),
              const SizedBox(height: 32),

              // Current month section
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'МЕСЯЦ',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => _changeMonth(-1),
                    icon: const Icon(Icons.chevron_left),
                  ),
                  SizedBox(
                    width: 130,
                    child: Text(
                      monthLabel,
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => _changeMonth(1),
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Карандаш — правка прямо здесь. «Часы» и «ДХД» считаются из дневных записей: нажмите на них, чтобы открыть месяц на «Главном».',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Colors.grey.shade600,
                  fontStyle: FontStyle.italic,
                ),
              ),
              const SizedBox(height: 12),

              // Monthly Hours (capped total) — read-only; tap to open
              // Главное and edit per-day entries for this month.
              _EditableStatCard(
                icon: Icons.access_time,
                label: 'Часы',
                value: hoursDisplay,
                iconColor: hoursColor ?? Theme.of(context).colorScheme.primary,
                backgroundColor: hoursColor?.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
                showEditIcon: false,
                onEdit: () => _openMonthOnHome(hoursProvider, selectedMonth),
              ),
              const Divider(),

              // Monthly Studies — month-level value, edit inline.
              _EditableStatCard(
                icon: Icons.school_outlined,
                label: 'Изучения',
                value: '$studies',
                onEdit: () => _editStudies(visitsProvider, selectedMonth),
              ),
              const Divider(),

              // DHD total — read-only display of summed creditHours; tap to
              // open Главное and edit per-day entries.
              _EditableStatCard(
                icon: Icons.workspace_premium_outlined,
                label: 'Кредит часов (ДХД)',
                value: TimeFormatter.formatHoursToTime(hourCredit),
                showEditIcon: false,
                onEdit: () => _openMonthOnHome(hoursProvider, selectedMonth),
              ),
              const Divider(),

              // Часы в служении — сумма HourEntry.hours без ДХД и без
              // 55-часового потолка, сразу под кредитом для сравнения.
              StatCard(
                icon: Icons.timelapse_outlined,
                label: 'Часы в служении',
                value: TimeFormatter.formatHoursToTime(
                  hoursProvider.getRegularEntryHoursForMonth(
                    selectedMonth.year,
                    selectedMonth.month,
                  ),
                ),
              ),
              const Divider(),

              // Реальные записи за месяц. Карточки выше показывают итог по
              // формуле (с ДХД и 55-часовым потолком), а здесь видно, что
              // фактически записано по дням.
              const SizedBox(height: 8),
              Text(
                'ЗАПИСИ ЗА МЕСЯЦ',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: Colors.grey.shade600,
                ),
              ),
              const SizedBox(height: 8),
              if (monthEntries.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Text(
                    'За этот месяц записей нет',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Colors.grey.shade600,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                )
              else
                ...monthEntries.map(
                  (entry) => _MonthEntryTile(
                    entry: entry,
                    onTap: () => _editEntry(entry),
                  ),
                ),
              const Divider(),
              const SizedBox(height: 8),

              InkWell(
                onTap: () => _editNote(visitsProvider, selectedMonth),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.sticky_note_2_outlined,
                        size: 24,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Примечание',
                              style: Theme.of(context).textTheme.bodyLarge,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              note.isEmpty ? '—' : note,
                              style: Theme.of(context).textTheme.bodyLarge
                                  ?.copyWith(fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: Theme.of(
                            context,
                          ).colorScheme.primary.withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.edit_outlined,
                          size: 16,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _editStudies(
    VisitsProvider visitsProvider,
    DateTime month,
  ) async {
    final current =
        visitsProvider.getEffectiveStudiesForMonth(month.year, month.month);
    var input = current.toString();
    final formKey = GlobalKey<FormState>();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Изучения — ${_formatMonthLabel(month)}'),
        content: Form(
          key: formKey,
          child: TextFormField(
            initialValue: input,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Количество изучений',
              border: OutlineInputBorder(),
            ),
            onChanged: (v) => input = v,
            validator: (v) {
              final parsed = int.tryParse((v ?? '').trim());
              if (parsed == null || parsed < 0) {
                return 'Введите целое число 0 или больше';
              }
              return null;
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Отмена'),
          ),
          TextButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(ctx, true);
              }
            },
            child: const Text('Сохранить'),
          ),
        ],
      ),
    );

    if (ok == true) {
      await visitsProvider.setManualStudies(month, int.parse(input.trim()));
    }
  }

  Future<void> _editEntry(HourEntry entry) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AddHoursScreen(entryToEdit: entry),
      ),
    );
  }

  void _openMonthOnHome(HoursProvider hoursProvider, DateTime month) {
    hoursProvider.setSelectedMonth(month);
    final firstDay = DateTime(month.year, month.month, 1);
    hoursProvider.setSelectedDay(firstDay);
    HomeScreen.changeTab(2);
  }

  Future<void> _editNote(
    VisitsProvider visitsProvider,
    DateTime month,
  ) async {
    var input =
        visitsProvider.getManualNoteForMonth(month.year, month.month);
    final controller = TextEditingController(text: input);

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Примечание — ${_formatMonthLabel(month)}'),
        content: TextField(
          controller: controller,
          maxLines: 5,
          keyboardType: TextInputType.multiline,
          decoration: const InputDecoration(
            labelText: 'Примечание',
            border: OutlineInputBorder(),
          ),
          onChanged: (v) => input = v,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Отмена'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Сохранить'),
          ),
        ],
      ),
    );

    if (ok == true) {
      await visitsProvider.setManualNote(month, input);
    }
  }
}

/// Одна строка списка «Записи за месяц»: дата слева, фактические часы и
/// (при наличии) ДХД справа. Нажатие открывает запись на редактирование.
class _MonthEntryTile extends StatelessWidget {
  final HourEntry entry;
  final VoidCallback onTap;

  const _MonthEntryTile({required this.entry, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dayLabel = DateFormat('d MMMM, EEE', 'ru').format(entry.date);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            Text(
              dayLabel,
              style: theme.textTheme.bodyMedium,
            ),
            const Spacer(),
            if (entry.hours > 0)
              _Pill(
                text: TimeFormatter.formatHoursToTime(entry.hours),
                background: theme.colorScheme.primaryContainer,
                foreground: theme.colorScheme.onPrimaryContainer,
              ),
            if (entry.creditHours > 0) ...[
              if (entry.hours > 0) const SizedBox(width: 6),
              _Pill(
                text:
                    'ДХД ${TimeFormatter.formatHoursToTime(entry.creditHours)}',
                background: Colors.green.withValues(alpha: 0.15),
                foreground: Colors.green.shade700,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final String text;
  final Color background;
  final Color foreground;

  const _Pill({
    required this.text,
    required this.background,
    required this.foreground,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          fontWeight: FontWeight.bold,
          color: foreground,
        ),
      ),
    );
  }
}

class _EditableStatCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color? iconColor;
  final Color? backgroundColor;
  final BorderRadius? borderRadius;
  final VoidCallback onEdit;

  /// Карточка остаётся нажимаемой, но без значка: он нужен только там,
  /// где правка происходит прямо здесь, — на «Изучениях».
  final bool showEditIcon;

  const _EditableStatCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.onEdit,
    this.iconColor,
    this.backgroundColor,
    this.borderRadius,
    this.showEditIcon = true,
  });

  @override
  Widget build(BuildContext context) {
    final primaryColor = Theme.of(context).colorScheme.primary;
    return InkWell(
      onTap: onEdit,
      borderRadius: borderRadius ?? BorderRadius.circular(8),
      child: StatCard(
        icon: icon,
        label: label,
        value: value,
        iconColor: iconColor,
        backgroundColor: backgroundColor,
        borderRadius: borderRadius,
        // Значок редактирования занимает собственное место в строке —
        // накладываясь через Stack, он закрывал значение карточки.
        trailing: showEditIcon
            ? Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: primaryColor.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.edit_outlined, size: 16, color: primaryColor),
              )
            : null,
      ),
    );
  }
}
