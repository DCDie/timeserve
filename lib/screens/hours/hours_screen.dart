import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/hour_entry.dart';
import '../../models/stand_booking.dart';
import '../../providers/hours_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/stand_bookings_provider.dart';
import '../../providers/visits_provider.dart';
import '../../utils/status_colors.dart';
import '../../utils/time_formatter.dart';
import '../../widgets/ios_glass.dart';
import '../../widgets/app_sheet.dart';
import '../../widgets/content_width.dart';
import '../../widgets/custom_app_bar.dart';
import '../../widgets/hours_calendar.dart';
import '../../widgets/quick_add_hours_sheet.dart';
import '../../widgets/quick_add_house_sheet.dart';
import '../../widgets/section_header.dart';
import '../home/home_screen.dart';
import '../territories/add_territory_screen.dart';
import '../visits/talk_sheet.dart';
import '../../widgets/app_dialog.dart';
import '../../widgets/ios_controls.dart';
import '../../widgets/row_group.dart';

String _capitalize(String text) =>
    '${text[0].toUpperCase()}${text.substring(1)}';

class HoursScreen extends StatefulWidget {
  const HoursScreen({super.key});

  @override
  State<HoursScreen> createState() => _HoursScreenState();
}

class _HoursScreenState extends State<HoursScreen> {
  bool _allBookings = false;

  Future<void> _openForm({
    HourEntry? entry,
    DateTime? date,
    double? hours,
    bool fromTimer = false,
  }) async {
    final saved = await QuickAddHoursSheet.show(
      context,
      entry: entry,
      initialDate: date,
      initialHours: hours,
      stopTimerOnSave: fromTimer,
    );
    if (saved == null || !mounted) return;
    // Показываем день, в который легла запись.
    _selectDay(saved);
  }

  void _selectDay(DateTime day) {
    context.read<HoursProvider>().setSelectedDay(day);
    context.read<VisitsProvider>().setSelectedMonth(
      DateTime(day.year, day.month),
    );
  }

  Future<void> _confirmReset() async {
    final confirmed = await confirmDialog(
      context,
      title: 'Сбросить таймер?',
      text: 'Время пропадёт без записи.',
      confirm: 'Сбросить',
      destructive: true,
    );
    if (confirmed && mounted) {
      context.read<HoursProvider>().resetTimer();
    }
  }

  Future<void> _deleteEntry(HourEntry entry) async {
    final messenger = ScaffoldMessenger.of(context);
    final deleted = await deleteHourEntryWithUndo(
      messenger,
      context.read<HoursProvider>(),
      entry,
    );
    if (!deleted) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Не удалось удалить запись.')),
      );
    }
  }

  Future<void> _showQuickMenu() async {
    final open = await showAppSheet<VoidCallback>(
      context,
      builder: (sheetContext) {
        Widget item(IconData icon, String title, VoidCallback onTap) =>
            ListTile(
              leading: Icon(icon),
              title: Text(title),
              onTap: () => Navigator.pop(sheetContext, onTap),
            );
        return AppSheet(
          title: 'Записать',
          children: [
            RowGroup(
              padding: EdgeInsets.zero,
              children: [
                item(Icons.schedule, 'Часы', _openForm),
                item(
                  Icons.chat_outlined,
                  'Разговор',
                  () => showTalkSheet(context),
                ),
                item(
                  Icons.home_outlined,
                  'Дом или квартира',
                  () => QuickAddHouseSheet.show(context),
                ),
                item(
                  Icons.map_outlined,
                  'Участок',
                  () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const AddTerritoryScreen(),
                    ),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
    if (mounted) open?.call();
  }

  @override
  Widget build(BuildContext context) {
    final add = PrimaryAction(
      icon: Icons.add,
      label: 'Записать',
      showLabel: true,
      onPressed: _showQuickMenu,
    );
    return Scaffold(
      extendBodyBehindAppBar: isIos,
      appBar: CustomAppBar(
        title: 'Главное',
        largeTitle: true,
        primaryAction: add,
      ),
      floatingActionButton: add.fab,
      body: ContentWidth(
        child: Consumer<HoursProvider>(
          builder: (context, hours, _) => ListView(
            // Android: снизу место под кнопку «Записать».
            padding: EdgeInsets.only(
              top: isIos ? 0 : 8,
              bottom: (isIos ? 16 : 96) + tabBarInset(context),
            ),
            // Всё строится сразу: экран короткий, а прокрутка не прыгает.
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const LargeTitle('Главное'),
                  // Иначе чтение с экрана сливает весь экран в один элемент.
                  Semantics(container: true, child: _timer(hours)),
                  Semantics(
                    container: true,
                    button: true,
                    child: _month(hours),
                  ),
                  _stand(),
                  const SectionHeader('Календарь'),
                  Semantics(
                    container: true,
                    child: IosCard(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: HoursCalendar(
                        hourEntries: hours.hourEntries,
                        month: hours.selectedMonth,
                        selectedDay: hours.selectedDay,
                        onMonthChanged: (month) {
                          hours.setSelectedMonth(month);
                          context.read<VisitsProvider>().setSelectedMonth(
                            month,
                          );
                        },
                        onDaySelected: _selectDay,
                      ),
                    ),
                  ),
                  ..._day(hours),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _timer(HoursProvider hours) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final running = hours.isTimerRunning;
    final foreground = running ? colors.onPrimaryContainer : colors.onSurface;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      decoration: BoxDecoration(
        color: running ? colors.primaryContainer : colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(isIos ? 26 : 12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 80,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                hours.formattedTimerTime,
                maxLines: 1,
                style: theme.textTheme.displayLargeEmphasized?.copyWith(
                  fontWeight: isIos ? FontWeight.w700 : null,
                  color: foreground,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
          if (running) ...[
            Text(
              'Начат в ${DateFormat('HH:mm, d MMMM', 'ru').format(hours.timerStartTime!)}',
              textAlign: TextAlign.center,
              style: TextStyle(color: foreground),
            ),
            const SizedBox(height: 12),
            FilledButton.tonal(
              // На primaryContainer обычная tonal-кнопка не видна.
              style: largeButtonStyle.merge(
                FilledButton.styleFrom(
                  backgroundColor: colors.surface,
                  foregroundColor: colors.onSurface,
                ),
              ),
              // День записи — день запуска, даже если уже перевалило за полночь.
              onPressed: () => _openForm(
                date: hours.timerStartTime,
                hours: hours.currentTimerHours,
                fromTimer: true,
              ),
              child: const Text(
                'Остановить и записать',
                textAlign: TextAlign.center,
              ),
            ),
            TextButton(
              style: TextButton.styleFrom(foregroundColor: foreground),
              onPressed: _confirmReset,
              child: const Text('Сбросить'),
            ),
          ] else ...[
            const SizedBox(height: 8),
            // iOS: главное действие залито акцентом.
            if (isIos)
              FilledButton.icon(
                style: largeButtonStyle,
                onPressed: hours.startTimer,
                icon: const Icon(Icons.play_arrow),
                label: const Text('Начать'),
              )
            else
              FilledButton.tonalIcon(
                style: largeButtonStyle,
                onPressed: hours.startTimer,
                icon: const Icon(Icons.play_arrow),
                label: const Text('Начать'),
              ),
          ],
        ],
      ),
    );
  }

  Widget _month(HoursProvider hours) {
    final theme = Theme.of(context);
    final muted = TextStyle(color: theme.colorScheme.mutedText);
    final goal = context.watch<SettingsProvider>().monthlyHourGoal;
    final now = DateTime.now();
    final studies = context.watch<VisitsProvider>().getEffectiveStudiesForMonth(
      now.year,
      now.month,
    );
    final service = hours.getRegularEntryHoursForMonth(now.year, now.month);
    var credit = 0.0;
    for (final e in hours.getEntriesForMonth(now.year, now.month)) {
      credit += e.creditHours;
    }
    // Потолок для ДХД считает хранилище.
    final norm = hours.getHoursForMonth(now.year, now.month);
    final time = TimeFormatter.formatHoursToTime;
    final capped = time(norm) != time(service + credit);

    final card = InkWell(
      onTap: () => HomeScreen.changeTab(0),
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 16, 16, isIos ? 16 : 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _capitalize(DateFormat('LLLL', 'ru').format(now)),
              style: theme.textTheme.titleMedium,
            ),
            if (goal != null) ...[
              Text(
                'В норму ${time(norm)} из ${time(goal.toDouble())}',
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              LinearProgressIndicator(
                value: (norm / goal).clamp(0.0, 1.0),
                semanticsLabel: 'Норма месяца',
              ),
              const SizedBox(height: 8),
              Text(
                '${norm >= goal ? 'Норма выполнена' : 'Осталось ${time(goal - norm)}'}'
                ' · изучений: $studies',
                style: muted,
              ),
            ] else
              Text(
                'Всего записано ${time(service + credit)} · изучений: $studies',
                style: muted,
              ),
            if (capped)
              Text('Часы с ДХД идут не больше 55 за месяц.', style: muted),
          ],
        ),
      ),
    );
    return IosCard(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: card,
    );
  }

  Widget _stand() {
    return Consumer2<StandBookingsProvider, SettingsProvider>(
      builder: (context, bookings, settings, _) {
        final signedIn = settings.settings.isSignedInToStand;
        // Первая загрузка, когда появились данные входа.
        if (signedIn &&
            bookings.lastFetchTime == null &&
            !bookings.isLoading &&
            bookings.error == null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            bookings.fetchBookings(settings);
          });
        }
        if (!signedIn && !bookings.sessionExpired) {
          return const SizedBox.shrink();
        }

        final theme = Theme.of(context);
        final upcoming = bookings.upcomingBookings;
        Widget section(List<Widget> children, {bool refresh = false}) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionHeader(
              'Стенд',
              action: refresh
                  ? IconButton(
                      icon: const Icon(Icons.refresh),
                      tooltip: 'Обновить',
                      onPressed: () => bookings.fetchBookings(settings),
                    )
                  : null,
            ),
            if (isIos)
              IosCard(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: children,
                ),
              )
            else
              ...children,
          ],
        );

        if (bookings.isLoading && bookings.bookings.isEmpty) {
          return section(const [
            Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: LoadingIndicator()),
            ),
          ]);
        }
        if (bookings.error != null && bookings.bookings.isEmpty) {
          return section([
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Ошибка загрузки записей стенда',
                    style: theme.textTheme.titleSmall,
                  ),
                  Text(
                    bookings.error!,
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                  if (bookings.sessionExpired)
                    TextButton(
                      onPressed: () => HomeScreen.changeTab(4),
                      child: const Text('Войти'),
                    )
                  else
                    TextButton(
                      onPressed: () {
                        bookings.resetFetchTime();
                        bookings.fetchBookings(settings);
                      },
                      child: const Text('Повторить'),
                    ),
                ],
              ),
            ),
          ]);
        }
        if (upcoming.isEmpty) return const SizedBox.shrink();

        final rest = upcoming.length - 1;
        return section(refresh: true, [
          for (final booking in _allBookings ? upcoming : upcoming.take(1))
            _booking(booking),
          if (rest > 0)
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: TextButton.icon(
                  onPressed: () => setState(() => _allBookings = !_allBookings),
                  iconAlignment: IconAlignment.end,
                  icon: Icon(
                    _allBookings ? Icons.expand_less : Icons.expand_more,
                  ),
                  label: Text(
                    _allBookings ? 'Свернуть' : 'Показать ещё: $rest',
                  ),
                ),
              ),
            ),
        ]);
      },
    );
  }

  Widget _booking(StandBooking booking) {
    final theme = Theme.of(context);
    final day = _capitalize(
      DateFormat('EEEE, d MMMM', 'ru').format(DateTime.parse(booking.date)),
    );
    final rows = <Widget>[
      if (booking.partners.isEmpty)
        const ListTile(title: Text('Ожидается партнер')),
      for (final partner in booking.partners)
        ListTile(
          title: Text(partner.name),
          subtitle: partner.phone.isEmpty ? null : Text(partner.phone),
          trailing: partner.phone.isEmpty
              ? null
              : IconButton(
                  icon: const Icon(Icons.call),
                  color: theme.colorScheme.primary,
                  style: isIos
                      ? IconButton.styleFrom(
                          backgroundColor: iosGrey(theme.brightness),
                        )
                      : null,
                  tooltip: 'Позвонить: ${partner.name}',
                  onPressed: () => _call(partner.phone),
                ),
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Text(
            '$day в ${booking.hour.toString().padLeft(2, '0')}:00',
            style: theme.textTheme.titleMedium,
          ),
        ),
        if (isIos) ...rows else RowGroup(children: rows),
      ],
    );
  }

  Future<void> _call(String phone) async {
    try {
      await launchUrl(
        Uri.parse('tel:$phone'),
        mode: LaunchMode.externalApplication,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Не удалось позвонить: $phone')));
    }
  }

  List<Widget> _day(HoursProvider hours) {
    final day = hours.selectedDay;
    final future = day.isAfter(DateTime.now());
    final date = DateFormat('d MMMM', 'ru').format(day);
    final entries = hours.hourEntries
        .where((e) => DateUtils.isSameDay(e.date, day))
        .toList();
    final theme = Theme.of(context);
    final muted = TextStyle(color: theme.colorScheme.mutedText);
    final time = TimeFormatter.formatHoursToTime;

    return [
      SectionHeader(_capitalize(DateFormat('EEEE, d MMMM', 'ru').format(day))),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FilledButton.tonalIcon(
              style: tonalStyle(context),
              onPressed: future ? null : () => _openForm(date: day),
              icon: const Icon(Icons.add),
              label: Text('Добавить за $date'),
            ),
            if (future)
              Text('Будущий день: часы можно записать позже', style: muted),
          ],
        ),
      ),
      const SizedBox(height: 8),
      RowGroup(
        children: [
          if (entries.isEmpty)
            ListTile(title: Text('Нет записей', style: muted)),
          for (final entry in entries)
            SwipeToDelete(
              key: ValueKey(entry.id),
              onDelete: () => _deleteEntry(entry),
              child: ListTile(
                onTap: () => _openForm(entry: entry),
                title: Text.rich(
                  TextSpan(
                    children: [
                      if (entry.hours > 0)
                        TextSpan(text: 'Служение ${time(entry.hours)}'),
                      if (entry.hours > 0 && entry.creditHours > 0)
                        const TextSpan(text: ' · '),
                      if (entry.creditHours > 0)
                        TextSpan(
                          text: 'ДХД ${time(entry.creditHours)}',
                          style: TextStyle(
                            color: theme.colorScheme.successText,
                          ),
                        ),
                    ],
                  ),
                ),
                subtitle: entry.notes?.isNotEmpty ?? false
                    ? Text(entry.notes!)
                    : null,
                trailing: Icon(
                  isIos ? Icons.chevron_right : Icons.edit_outlined,
                  color: isIos ? theme.colorScheme.onSurfaceVariant : null,
                  semanticLabel: 'Правка',
                ),
              ),
            ),
        ],
      ),
    ];
  }
}
