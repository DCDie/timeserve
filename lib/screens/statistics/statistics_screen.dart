import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import '../../models/hour_entry.dart';
import '../../providers/hours_provider.dart';
import '../../providers/visits_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/ios_glass.dart';
import '../../widgets/content_width.dart';
import '../../widgets/custom_app_bar.dart';
import '../../widgets/section_header.dart';
import '../../utils/month_report.dart';
import '../../utils/time_formatter.dart';
import '../home/home_screen.dart';
import '../../widgets/row_group.dart';
import '../../widgets/quick_add_hours_sheet.dart';
import '../../widgets/app_sheet.dart';
import 'month_sheets.dart';
import 'service_year_section.dart';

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
    final current = context.read<VisitsProvider>().selectedMonth;
    _selectMonth(DateTime(current.year, current.month + delta));
  }

  void _selectMonth(DateTime month) {
    context.read<HoursProvider>().setSelectedMonth(month);
    context.read<VisitsProvider>().setSelectedMonth(month);
    _scrollController.jumpTo(0);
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
    final theme = Theme.of(context);
    final muted = TextStyle(color: theme.colorScheme.onSurfaceVariant);
    return Scaffold(
      // Без явного leading: экран работает и как вкладка «Статистика»
      // (возвращаться некуда — стрелки нет), и как пушнутый маршрут из
      // «Ещё», где AppBar сам подставит кнопку «назад».
      extendBodyBehindAppBar: isIos,
      appBar: const CustomAppBar(title: 'Статистика', largeTitle: true),
      body: ContentWidth(
        child: Consumer3<HoursProvider, VisitsProvider, SettingsProvider>(
          builder:
              (context, hoursProvider, visitsProvider, settingsProvider, _) {
                final month = visitsProvider.selectedMonth;
                final goal = settingsProvider.monthlyHourGoal;
                // Не из кэша VisitsProvider: запись правят прямо отсюда, и ДХД
                // в отчёте остался бы прежним.
                final credit = visitsProvider.getCreditHoursForMonth(
                  month.year,
                  month.month,
                );
                final regular = hoursProvider.getRegularEntryHoursForMonth(
                  month.year,
                  month.month,
                );
                final inNorm = hoursProvider.getHoursForMonth(
                  month.year,
                  month.month,
                );
                final studies = visitsProvider.currentMonthStudies;
                final note = visitsProvider.currentMonthNote;
                final report = monthReportText(
                  month: month,
                  serviceType: settingsProvider.settings.serviceType,
                  regularHours: regular,
                  creditHours: credit,
                  studies: studies,
                  note: note,
                );
                final entries = hoursProvider
                    .getEntriesForMonth(month.year, month.month)
                    .reversed
                    .toList();
                final time = TimeFormatter.formatHoursToTime;
                final manual = visitsProvider.hasManualStudies(month);

                final header = <Widget>[
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Row(
                      children: [
                        IconButton(
                          onPressed: () => _changeMonth(-1),
                          tooltip: 'Предыдущий месяц',
                          icon: const Icon(Icons.chevron_left),
                          color: isIos ? theme.colorScheme.primary : null,
                        ),
                        Expanded(
                          child: Text(
                            _formatMonthLabel(month),
                            textAlign: TextAlign.center,
                            style: theme.textTheme.titleMedium,
                          ),
                        ),
                        IconButton(
                          onPressed: () => _changeMonth(1),
                          tooltip: 'Следующий месяц',
                          icon: const Icon(Icons.chevron_right),
                          color: isIos ? theme.colorScheme.primary : null,
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          time(goal == null ? regular + credit : inNorm),
                          textAlign: TextAlign.center,
                          style: theme.textTheme.displaySmallEmphasized
                              ?.copyWith(
                                fontWeight: isIos ? FontWeight.w700 : null,
                              ),
                        ),
                        Text(
                          goal == null
                              ? 'всего записано'
                              : 'из ${time(goal.toDouble())} в норму',
                          textAlign: TextAlign.center,
                          style: muted,
                        ),
                        if (goal != null) ...[
                          const SizedBox(height: 8),
                          LinearProgressIndicator(
                            value: (inNorm / goal).clamp(0.0, 1.0),
                            semanticsLabel: 'Норма месяца',
                          ),
                          const SizedBox(height: 8),
                          Text(
                            inNorm >= goal
                                ? 'Норма выполнена'
                                : 'Осталось ${time(goal - inNorm)}',
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ],
                    ),
                  ),
                ];

                // Не ListView: всё ниже первого экрана тоже должно читаться
                // TalkBack и находиться прокруткой.
                return SingleChildScrollView(
                  controller: _scrollController,
                  padding: EdgeInsets.only(bottom: 24 + tabBarInset(context)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const LargeTitle('Статистика', toolbar: false),
                      if (isIos)
                        IosCard(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: header,
                          ),
                        )
                      else
                        ...header,
                      if (isIos) const SizedBox(height: 12),
                      RowGroup(
                        children: [
                          _StatRow(
                            label: 'Часы служения',
                            value: time(regular),
                          ),
                          _StatRow(label: 'ДХД', value: time(credit)),
                          _StatRow(
                            label: 'Изучения',
                            value: '$studies',
                            subtitle: manual
                                ? 'Вписано вручную'
                                : visitsProvider.currentMonthStudyNames.join(
                                    ', ',
                                  ),
                            onTap: () => showStudiesSheet(context, month),
                          ),
                          _StatRow(
                            label: 'Примечание',
                            value: note.isEmpty && credit > 0 ? 'Нет' : '',
                            subtitle: note.isNotEmpty
                                ? note
                                : (credit > 0 ? 'ДХД добавится сам' : 'Нет'),
                            onTap: () => showNoteSheet(context, month),
                          ),
                        ],
                      ),
                      if (goal != null && credit > 0 && regular + credit > 55)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Text(
                            'Вместе с ДХД в норму идёт не больше 55 часов',
                            style: muted,
                          ),
                        ),
                      const SectionHeader('Что уйдёт в отчёт'),
                      Container(
                        margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(isIos ? 26 : 12),
                        ),
                        child: Text(
                          report ?? 'За этот месяц отправлять пока нечего',
                          key: const Key('report'),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Builder(
                          builder: (buttonContext) => FilledButton.icon(
                            style: isIos ? largeButtonStyle : null,
                            onPressed: report == null
                                ? null
                                : () => _sendReport(buttonContext, report),
                            icon: Icon(isIos ? Icons.ios_share : Icons.send),
                            label: const Text('Отправить отчёт'),
                          ),
                        ),
                      ),
                      ServiceYearSection(
                        selectedMonth: month,
                        onMonthSelected: _selectMonth,
                      ),
                      const SectionHeader('Записи за месяц'),
                      if (entries.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text('Нет записей', style: muted),
                        )
                      else if (isIos)
                        RowGroup(
                          children: [
                            for (final entry in entries) _entryTile(entry),
                          ],
                        )
                      else
                        for (final entry in entries) _entryTile(entry),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: TextButton.icon(
                            onPressed: () =>
                                _openMonthOnHome(hoursProvider, month),
                            icon: const Icon(Icons.calendar_month),
                            label: const Text('Показать на календаре'),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
        ),
      ),
    );
  }

  Widget _entryTile(HourEntry entry) {
    final time = TimeFormatter.formatHoursToTime;
    return ListTile(
      title: Text(DateFormat('d MMMM, EEE', 'ru').format(entry.date)),
      subtitle: Text(
        [
          if (entry.hours > 0) 'Служение ${time(entry.hours)}',
          if (entry.creditHours > 0) 'ДХД ${time(entry.creditHours)}',
        ].join(' · '),
      ),
      trailing: Icon(
        isIos ? Icons.chevron_right : Icons.edit_outlined,
        color: isIos ? Theme.of(context).colorScheme.onSurfaceVariant : null,
      ),
      onTap: () => QuickAddHoursSheet.show(context, entry: entry),
    );
  }

  void _openMonthOnHome(HoursProvider hoursProvider, DateTime month) {
    final now = DateTime.now();
    hoursProvider.setSelectedMonth(month);
    hoursProvider.setSelectedDay(
      now.year == month.year && now.month == month.month
          ? now
          : DateTime(month.year, month.month),
    );
    HomeScreen.changeTab(2);
  }
}

/// Строка статистики: подпись и пояснение слева, значение справа; с [onTap]
/// — правка.
class _StatRow extends StatelessWidget {
  final String label;
  final String value;
  final String? subtitle;
  final VoidCallback? onTap;

  const _StatRow({
    required this.label,
    required this.value,
    this.subtitle,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    // При крупном шрифте значение под подписью: рядом подпись рвётся по буквам.
    final stacked = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final valueText = Text(
      value,
      style: theme.textTheme.bodyLarge?.copyWith(
        color: colors.onSurfaceVariant,
      ),
    );
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: theme.textTheme.bodyLarge),
                  if (stacked && value.isNotEmpty) valueText,
                  if (subtitle?.isNotEmpty ?? false)
                    Text(
                      subtitle!,
                      style: TextStyle(color: colors.onSurfaceVariant),
                    ),
                ],
              ),
            ),
            if (!stacked) ...[const SizedBox(width: 16), valueText],
            const SizedBox(width: 16),
            // Пустое место держит значения в одну колонку.
            SizedBox(
              width: 24,
              child: onTap == null
                  ? null
                  : Icon(
                      isIos ? Icons.chevron_right : Icons.edit_outlined,
                      color: colors.onSurfaceVariant,
                    ),
            ),
          ],
        ),
      ),
    );
    if (onTap == null) return MergeSemantics(child: row);
    return Semantics(
      button: true,
      child: InkWell(onTap: onTap, child: row),
    );
  }
}
