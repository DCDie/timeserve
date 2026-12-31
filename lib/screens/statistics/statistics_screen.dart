import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import '../../models/hour_entry.dart';
import '../../providers/hours_provider.dart';
import '../../providers/visits_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/content_width.dart';
import '../../widgets/custom_app_bar.dart';
import '../../utils/month_report.dart';
import '../../utils/status_colors.dart';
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


  Future<void> _sendReport(BuildContext buttonContext, String text) async {
    // iPad показывает меню отправки у кнопки и без её рамки падает.
    final box = buttonContext.findRenderObject()! as RenderBox;
    try {
      await SharePlus.instance.share(
        ShareParams(
          text: text,
          subject: text.split('\n').first,
          sharePositionOrigin: box.localToGlobal(Offset.zero) & box.size,
        ),
      );
    } catch (e) {
      debugPrint('Error sharing report: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Не удалось открыть меню отправки. Попробуйте ещё раз.',
          ),
        ),
      );
    }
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
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      // Без явного leading: экран работает и как вкладка «Статистика»
      // (возвращаться некуда — стрелки нет), и как пушнутый маршрут из
      // «Ещё», где AppBar сам подставит кнопку «назад».
      appBar: const CustomAppBar(title: 'Статистика', showLogo: false),
      body: ContentWidth(
        child: Consumer3<HoursProvider, VisitsProvider, SettingsProvider>(
        builder: (context, hoursProvider, visitsProvider, settingsProvider, child) {
          // Yearly statistics
          final currentYearHours = hoursProvider.currentYearHours;
          final yearlyGoalHours = settingsProvider.yearlyHourGoal;
          final serviceYearPeriod = hoursProvider.currentServiceYearPeriod;
          final serviceYearLabel =
              '${DateFormat('dd.MM.yyyy').format(serviceYearPeriod.start)}–${DateFormat('dd.MM.yyyy').format(serviceYearPeriod.end)}';

          // Monthly statistics
          final goalHours = settingsProvider.monthlyHourGoal;
          final studies = visitsProvider.currentMonthStudies;
          final hourCredit = visitsProvider.currentMonthHourCredit;
          final note = visitsProvider.currentMonthNote;
          final selectedMonth = visitsProvider.selectedMonth;
          final monthLabel = _formatMonthLabel(selectedMonth);
          // Не currentMonthHours: месяц HoursProvider меняется и с главного
          // экрана, и часы разошлись бы с подписью месяца.
          final currentHours = hoursProvider.getHoursForMonth(
            selectedMonth.year,
            selectedMonth.month,
          );
          final regularHours = hoursProvider.getRegularEntryHoursForMonth(
            selectedMonth.year,
            selectedMonth.month,
          );
          final report = monthReportText(
            month: selectedMonth,
            serviceType: settingsProvider.settings.serviceType,
            regularHours: regularHours,
            creditHours: hourCredit,
            studies: studies,
            note: note,
          );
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
          String? yearlyHoursNote;
          bool? yearlyOk;
          if (yearlyGoalHours == null) {
            yearlyHoursDisplay = TimeFormatter.formatHoursWithLabel(
              currentYearHours,
            );
          } else {
            final remaining = yearlyGoalHours - currentYearHours;
            yearlyHoursDisplay =
                '${TimeFormatter.formatHoursToTime(currentYearHours)} / ${TimeFormatter.formatHoursToTime(yearlyGoalHours.toDouble())}';
            if (remaining <= 0) {
              yearlyHoursNote = 'норма выполнена';
              yearlyOk = true;
            } else {
              yearlyHoursNote =
                  'осталось ${TimeFormatter.formatHoursToTime(remaining.toDouble())}';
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
              yearlyOk = hoursThroughPriorMonths >= expectedThroughPriorMonths;
            }
          }

          // Monthly hours display
          String hoursDisplay;
          String? hoursNote;
          bool? monthOk;
          if (goalHours == null) {
            hoursDisplay = TimeFormatter.formatHoursWithLabel(currentHours);
          } else {
            final remaining = goalHours - currentHours;
            hoursDisplay =
                '${TimeFormatter.formatHoursToTime(currentHours)} / ${TimeFormatter.formatHoursToTime(goalHours.toDouble())}';
            monthOk = remaining <= 0;
            hoursNote = monthOk
                ? 'норма выполнена'
                : 'осталось ${TimeFormatter.formatHoursToTime(remaining.toDouble())}';
          }

          Color? statusText(bool? ok) => ok == null
              ? null
              : (ok ? colors.successText : colors.warningText);
          Color? statusBackground(bool? ok) => ok == null
              ? null
              : (ok ? colors.successBackground : colors.warningBackground);

          return ListView(
            controller: _scrollController,
            padding: const EdgeInsets.all(16),
            children: [
              // Yearly statistics section
              Text(
                'ЗА ГОД',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: colors.mutedText,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                serviceYearLabel,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: colors.mutedText),
              ),
              const SizedBox(height: 16),

              // Yearly Hours (capped total)
              _StatRow(
                icon: Icons.access_time,
                label: 'Часы в отчёт',
                value: yearlyHoursDisplay,
                note: yearlyHoursNote,
                accent: statusText(yearlyOk),
                backgroundColor: statusBackground(yearlyOk),
              ),
              const Divider(),

              // Yearly raw regular hours (sum of HourEntry.hours, no cap,
              // no DHD). Lets the user see how much of the capped total
              // above is their own real working time.
              _StatRow(
                icon: Icons.timelapse_outlined,
                label: 'Часы без ДХД',
                value: TimeFormatter.formatHoursToTime(
                  hoursProvider.currentServiceYearRegularHours,
                ),
              ),
              const Divider(),
              const SizedBox(height: 32),

              // Current month section
              Text(
                'МЕСЯЦ',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: colors.mutedText,
                ),
              ),
              Row(
                children: [
                  IconButton(
                    onPressed: () => _changeMonth(-1),
                    tooltip: 'Предыдущий месяц',
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Expanded(
                    child: Text(
                      monthLabel,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: colors.mutedText,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => _changeMonth(1),
                    tooltip: 'Следующий месяц',
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // Monthly Hours (capped total) — read-only; tap to open
              // Главное and edit per-day entries for this month.
              _StatRow(
                icon: Icons.access_time,
                label: 'Часы в отчёт',
                value: hoursDisplay,
                note: hoursNote,
                accent: statusText(monthOk),
                backgroundColor: statusBackground(monthOk),
                trailing: Icons.chevron_right,
                onTap: () => _openMonthOnHome(hoursProvider, selectedMonth),
              ),
              const Divider(),

              // Monthly Studies — month-level value, edit inline.
              _StatRow(
                icon: Icons.school_outlined,
                label: 'Изучения',
                value: '$studies',
                trailing: Icons.edit_outlined,
                onTap: () => _editStudies(visitsProvider, selectedMonth),
              ),
              const Divider(),

              // DHD total — read-only display of summed creditHours; tap to
              // open Главное and edit per-day entries.
              _StatRow(
                icon: Icons.workspace_premium_outlined,
                label: 'Кредит часов (ДХД)',
                value: TimeFormatter.formatHoursToTime(hourCredit),
                trailing: Icons.chevron_right,
                onTap: () => _openMonthOnHome(hoursProvider, selectedMonth),
              ),
              const Divider(),

              // Сумма HourEntry.hours без ДХД и без 55-часового потолка,
              // сразу под кредитом для сравнения.
              _StatRow(
                icon: Icons.timelapse_outlined,
                label: 'Часы без ДХД',
                value: TimeFormatter.formatHoursToTime(regularHours),
              ),
              const Divider(),
              const SizedBox(height: 8),
              Builder(
                builder: (buttonContext) => FilledButton.icon(
                  onPressed: report == null
                      ? null
                      : () => _sendReport(buttonContext, report),
                  icon: const Icon(Icons.send),
                  label: const Text('Отправить отчёт'),
                ),
              ),
              const SizedBox(height: 8),

              // Реальные записи за месяц. Карточки выше показывают итог по
              // формуле (с ДХД и 55-часовым потолком), а здесь видно, что
              // фактически записано по дням.
              const SizedBox(height: 8),
              Text(
                'ЗАПИСИ ЗА МЕСЯЦ',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: colors.mutedText,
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
                      color: colors.mutedText,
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

              Semantics(
                button: true,
                child: InkWell(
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
              ),
            ],
          );
        },
        ),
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

    return Semantics(
      button: true,
      child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: [
            Text(
              dayLabel,
              style: theme.textTheme.bodyMedium,
            ),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                if (entry.hours > 0)
                  _Pill(
                    text: TimeFormatter.formatHoursToTime(entry.hours),
                    background: theme.colorScheme.primaryContainer,
                    foreground: theme.colorScheme.onPrimaryContainer,
                  ),
                if (entry.creditHours > 0)
                  _Pill(
                    text:
                        'ДХД ${TimeFormatter.formatHoursToTime(entry.creditHours)}',
                    background: theme.colorScheme.successBackground,
                    foreground: theme.colorScheme.successText,
                  ),
              ],
            ),
          ],
        ),
        ),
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

/// Строка статистики: подпись и значение переносятся при крупном шрифте,
/// [note] — отдельной мелкой строкой.
class _StatRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final String? note;
  final Color? accent;
  final Color? backgroundColor;
  final IconData? trailing;
  final VoidCallback? onTap;

  const _StatRow({
    required this.icon,
    required this.label,
    required this.value,
    this.note,
    this.accent,
    this.backgroundColor,
    this.trailing,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final textColor = backgroundColor == null ? null : accent;
    final row = Ink(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, size: 24, color: accent ?? primary),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: 12,
                  children: [
                    Text(
                      label,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: textColor,
                      ),
                    ),
                    Text(
                      value,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: textColor,
                      ),
                    ),
                  ],
                ),
                if (note != null)
                  Text(
                    note!,
                    textAlign: TextAlign.right,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: textColor,
                    ),
                  ),
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 8),
            Icon(trailing, size: 20, color: textColor ?? primary),
          ],
        ],
      ),
    );
    if (onTap == null) return row;
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: row,
      ),
    );
  }
}
