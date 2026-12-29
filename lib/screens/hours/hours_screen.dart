import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../providers/hours_provider.dart';
import '../../providers/visits_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/stand_bookings_provider.dart';
import '../../widgets/custom_app_bar.dart';
import '../../widgets/hours_calendar.dart';
import '../../utils/time_formatter.dart';
import '../../models/hour_entry.dart';
import 'add_hours_screen.dart';

class HoursScreen extends StatefulWidget {
  const HoursScreen({super.key});

  @override
  State<HoursScreen> createState() => _HoursScreenState();
}

class _HoursScreenState extends State<HoursScreen> {
  void _showStopTimerDialog(BuildContext context, HoursProvider hoursProvider) {
    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('Остановить таймер?'),
          content: const Text(
            'Таймер остановится, когда вы сохраните запись. '
            '«Сбросить» удалит время без сохранения.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
              },
              child: const Text('Отмена'),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                hoursProvider.resetTimer();
              },
              child: const Text('Сбросить', style: TextStyle(color: Colors.red)),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                final timerHours = hoursProvider.currentTimerHours;

                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => AddHoursScreen(
                      initialHours: timerHours,
                      stopTimerOnSave: true,
                    ),
                  ),
                );
              },
              child: const Text('Сохранить'),
            ),
          ],
        );
      },
    );
  }

  void _showDeleteDialog(
    BuildContext context,
    HourEntry entry,
    HoursProvider hoursProvider,
  ) {
    final hoursLabel = TimeFormatter.formatHoursToTime(entry.hours);
    final creditLabel = entry.creditHours > 0
        ? ', ДХД ${TimeFormatter.formatHoursToTime(entry.creditHours)}'
        : '';
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Удалить запись?'),
        content: Text(
          'Вы уверены, что хотите удалить запись от ${DateFormat('dd.MM.yyyy').format(entry.date)} '
          '($hoursLabel$creditLabel)?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Отмена'),
          ),
          TextButton(
            onPressed: () async {
              await hoursProvider.deleteHourEntry(entry.id);
              if (context.mounted) {
                Navigator.pop(context);
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(const SnackBar(content: Text('Запись удалена')));
              }
            },
            child: const Text('Удалить', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: CustomAppBar(title: 'Главное'),
      body: Consumer<HoursProvider>(
        builder: (context, hoursProvider, child) {
          final currentHours = hoursProvider.currentMonthHours;
          final currentStudies = context
              .watch<VisitsProvider>()
              .currentMonthStudies;
          final settingsProvider = context.watch<SettingsProvider>();
          final goalHours = settingsProvider.monthlyHourGoal?.toDouble();

          return SingleChildScrollView(
            child: Column(
              children: [
                // Timer section
                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: hoursProvider.isTimerRunning
                          ? Theme.of(context).colorScheme.primaryContainer
                          : Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: hoursProvider.isTimerRunning
                            ? Theme.of(context).colorScheme.primary
                            : Colors.grey.shade300,
                        width: 2,
                      ),
                    ),
                    child: Column(
                      children: [
                        // Timer display
                        SizedBox(
                          width: double.infinity,
                          child: Text(
                            hoursProvider.formattedTimerTime,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.displayMedium
                                ?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: hoursProvider.isTimerRunning
                                      ? Theme.of(
                                          context,
                                        ).colorScheme.onPrimaryContainer
                                      : Colors.grey.shade700,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                          ),
                        ),
                        const SizedBox(height: 24),
                        // Start/Stop button
                        ElevatedButton.icon(
                          onPressed: () {
                            if (hoursProvider.isTimerRunning) {
                              _showStopTimerDialog(context, hoursProvider);
                            } else {
                              hoursProvider.startTimer();
                            }
                          },
                          icon: Icon(
                            hoursProvider.isTimerRunning
                                ? Icons.stop
                                : Icons.play_arrow,
                          ),
                          label: Text(
                            hoursProvider.isTimerRunning
                                ? 'Остановить'
                                : 'Запустить',
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: hoursProvider.isTimerRunning
                                ? Colors.red
                                : Theme.of(context).colorScheme.primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 32,
                              vertical: 16,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Add hours button
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16.0),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const AddHoursScreen(),
                          ),
                        );
                      },
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        height: 80,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: Theme.of(context).colorScheme.primary,
                            width: 2,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Theme.of(
                                context,
                              ).colorScheme.primary.withValues(alpha: 0.2),
                              spreadRadius: 1,
                              blurRadius: 4,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Center(
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.add,
                                size: 32,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Добавить часы вручную',
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.primary,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // Current month summary
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'СТАТИСТИКА',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: Colors.grey.shade600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.grey.withValues(alpha: 0.1),
                              spreadRadius: 1,
                              blurRadius: 4,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.access_time,
                                  color: Theme.of(context).colorScheme.primary,
                                ),
                                const SizedBox(width: 12),
                                Text(
                                  goalHours != null
                                      ? '${TimeFormatter.formatHoursToTime(currentHours)} / ${TimeFormatter.formatHoursToTime(goalHours.toDouble())}'
                                      : TimeFormatter.formatHoursWithLabel(
                                          currentHours,
                                        ),
                                  style: Theme.of(
                                    context,
                                  ).textTheme.titleMedium,
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Icon(
                                  Icons.school_outlined,
                                  color: Theme.of(context).colorScheme.primary,
                                ),
                                const SizedBox(width: 12),
                                Text(
                                  'Изучения: $currentStudies',
                                  style: Theme.of(
                                    context,
                                  ).textTheme.titleMedium,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 24),

                // Stand Bookings Section
                Consumer2<StandBookingsProvider, SettingsProvider>(
                  builder: (context, bookingsProvider, settingsProvider, child) {
                    // Fetch bookings when credentials are available (only once)
                    if (settingsProvider.settings.standUsername != null &&
                        settingsProvider.settings.standUsername!.isNotEmpty &&
                        bookingsProvider.lastFetchTime == null &&
                        !bookingsProvider.isLoading &&
                        bookingsProvider.error == null) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        bookingsProvider.fetchBookings(settingsProvider);
                      });
                    }

                    if (settingsProvider.settings.standUsername == null ||
                        settingsProvider.settings.standUsername!.isEmpty) {
                      return const SizedBox.shrink();
                    }

                    if (bookingsProvider.isLoading &&
                        bookingsProvider.bookings.isEmpty) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16.0),
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.grey.withValues(alpha: 0.1),
                                spreadRadius: 1,
                                blurRadius: 4,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: const Center(
                            child: CircularProgressIndicator(),
                          ),
                        ),
                      );
                    }

                    if (bookingsProvider.error != null &&
                        bookingsProvider.bookings.isEmpty) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16.0),
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.grey.withValues(alpha: 0.1),
                                spreadRadius: 1,
                                blurRadius: 4,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Column(
                            children: [
                              Text(
                                'Ошибка загрузки записей стенда',
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                bookingsProvider.error!,
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(color: Colors.red),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 8),
                              TextButton(
                                onPressed: () {
                                  bookingsProvider.resetFetchTime();
                                  bookingsProvider.fetchBookings(
                                    settingsProvider,
                                  );
                                },
                                child: const Text('Повторить'),
                              ),
                            ],
                          ),
                        ),
                      );
                    }

                    final upcomingBookings = bookingsProvider.upcomingBookings;
                    if (upcomingBookings.isEmpty) {
                      return const SizedBox.shrink();
                    }

                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'МОИ ЗАПИСИ НА СТЕНДЕ',
                                style: Theme.of(context).textTheme.titleSmall
                                    ?.copyWith(
                                      fontWeight: FontWeight.bold,
                                      color: Colors.grey.shade600,
                                    ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.refresh),
                                onPressed: () {
                                  bookingsProvider.fetchBookings(
                                    settingsProvider,
                                  );
                                },
                                tooltip: 'Обновить',
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          ...upcomingBookings.take(5).map((booking) {
                            try {
                              final bookingDate = DateTime.parse(booking.date);
                              final bookingDateTime = DateTime(
                                bookingDate.year,
                                bookingDate.month,
                                bookingDate.day,
                                booking.hour,
                              );
                              final dateStr = DateFormat(
                                'dd.MM.yyyy',
                              ).format(bookingDateTime);
                              final timeStr =
                                  '${booking.hour.toString().padLeft(2, '0')}:00';

                              return Card(
                                margin: const EdgeInsets.only(bottom: 12),
                                child: InkWell(
                                  onTap:
                                      booking.partners.isNotEmpty &&
                                          booking
                                              .partners
                                              .first
                                              .phone
                                              .isNotEmpty
                                      ? () async {
                                          final partner =
                                              booking.partners.first;
                                          final uri = Uri.parse(
                                            'tel:${partner.phone}',
                                          );
                                          try {
                                            await launchUrl(
                                              uri,
                                              mode: LaunchMode
                                                  .externalApplication,
                                            );
                                          } catch (e) {
                                            if (context.mounted) {
                                              ScaffoldMessenger.of(
                                                context,
                                              ).showSnackBar(
                                                SnackBar(
                                                  content: Text(
                                                    'Не удалось позвонить: ${partner.phone}',
                                                  ),
                                                ),
                                              );
                                            }
                                          }
                                        }
                                      : null,
                                  child: ListTile(
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 8,
                                    ),
                                    leading: Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.primaryContainer,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Icon(
                                        Icons.event,
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.onPrimaryContainer,
                                        size: 20,
                                      ),
                                    ),
                                    title: Text(
                                      '$dateStr в $timeStr',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.bold,
                                          ),
                                    ),
                                    subtitle: booking.partners.isNotEmpty
                                        ? Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              const SizedBox(height: 4),
                                              ...booking.partners.map((
                                                partner,
                                              ) {
                                                return Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                        bottom: 6,
                                                      ),
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Text(
                                                        partner.name,
                                                        style: Theme.of(context)
                                                            .textTheme
                                                            .bodySmall
                                                            ?.copyWith(
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w500,
                                                            ),
                                                      ),
                                                      if (partner
                                                          .phone
                                                          .isNotEmpty) ...[
                                                        const SizedBox(
                                                          height: 2,
                                                        ),
                                                        Row(
                                                          mainAxisSize:
                                                              MainAxisSize.min,
                                                          children: [
                                                            Icon(
                                                              Icons.phone,
                                                              size: 14,
                                                              color:
                                                                  Theme.of(
                                                                        context,
                                                                      )
                                                                      .colorScheme
                                                                      .primary,
                                                            ),
                                                            const SizedBox(
                                                              width: 4,
                                                            ),
                                                            Text(
                                                              partner.phone,
                                                              style: Theme.of(context)
                                                                  .textTheme
                                                                  .bodySmall
                                                                  ?.copyWith(
                                                                    color: Theme.of(
                                                                      context,
                                                                    ).colorScheme.primary,
                                                                    decoration:
                                                                        TextDecoration
                                                                            .underline,
                                                                  ),
                                                            ),
                                                          ],
                                                        ),
                                                      ],
                                                    ],
                                                  ),
                                                );
                                              }),
                                            ],
                                          )
                                        : const Text('Ожидается партнер'),
                                    trailing: booking.isPast
                                        ? const Icon(
                                            Icons.check_circle,
                                            color: Colors.grey,
                                          )
                                        : const Icon(
                                            Icons.access_time,
                                            color: Colors.orange,
                                          ),
                                  ),
                                ),
                              );
                            } catch (e) {
                              return const SizedBox.shrink();
                            }
                          }),
                          if (upcomingBookings.length > 5)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(
                                'И еще ${upcomingBookings.length - 5} записей',
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(color: Colors.grey.shade600),
                                textAlign: TextAlign.center,
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),

                const SizedBox(height: 24),

                // Calendar
                HoursCalendar(
                  hourEntries: hoursProvider.hourEntries,
                  initialMonth: hoursProvider.selectedMonth,
                  selectedDay: hoursProvider.selectedDay,
                  onMonthChanged: (month) {
                    hoursProvider.setSelectedMonth(month);
                    context.read<VisitsProvider>().setSelectedMonth(month);
                  },
                  onDaySelected: (day) {
                    hoursProvider.setSelectedDay(day);
                    context.read<VisitsProvider>().setSelectedMonth(
                      DateTime(day.year, day.month),
                    );
                  },
                ),

                const SizedBox(height: 24),

                // Hour entries list
                Builder(
                  builder: (context) {
                    // Filter entries by selected day
                    final selectedDay = hoursProvider.selectedDay;
                    final filteredEntries = hoursProvider.hourEntries.where((
                      entry,
                    ) {
                      return entry.date.year == selectedDay.year &&
                          entry.date.month == selectedDay.month &&
                          entry.date.day == selectedDay.day;
                    }).toList();

                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'ЗАПИСИ',
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.grey.shade600,
                                ),
                          ),
                          const SizedBox(height: 8),
                          if (filteredEntries.isEmpty)
                            Container(
                              padding: const EdgeInsets.all(24),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.grey.withValues(alpha: 0.1),
                                    spreadRadius: 1,
                                    blurRadius: 4,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: Center(
                                child: Text(
                                  'Нет записей',
                                  style: Theme.of(context).textTheme.bodyMedium
                                      ?.copyWith(color: Colors.grey.shade600),
                                ),
                              ),
                            )
                          else
                            ...filteredEntries.map((entry) {
                              return Card(
                                margin: const EdgeInsets.only(bottom: 12),
                                child: ListTile(
                                  onTap: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => AddHoursScreen(
                                          entryToEdit: entry,
                                        ),
                                      ),
                                    );
                                  },
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 8,
                                  ),
                                  title: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.center,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          DateFormat(
                                            'dd.MM.yyyy',
                                          ).format(entry.date),
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleMedium
                                              ?.copyWith(
                                                fontWeight: FontWeight.bold,
                                              ),
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 6,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Theme.of(
                                            context,
                                          ).colorScheme.primaryContainer,
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                        ),
                                        child: Text(
                                          TimeFormatter.formatHoursToTime(
                                            entry.hours,
                                          ),
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleSmall
                                              ?.copyWith(
                                                fontWeight: FontWeight.bold,
                                                color: Theme.of(context)
                                                    .colorScheme
                                                    .onPrimaryContainer,
                                              ),
                                        ),
                                      ),
                                      if (entry.creditHours > 0) ...[
                                        const SizedBox(width: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 6,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.green.withValues(
                                              alpha: 0.15,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                          ),
                                          child: Text(
                                            'ДХД ${TimeFormatter.formatHoursToTime(entry.creditHours)}',
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall
                                                ?.copyWith(
                                                  fontWeight: FontWeight.bold,
                                                  color: Colors.green.shade700,
                                                ),
                                          ),
                                        ),
                                      ],
                                      const SizedBox(width: 12),
                                      IconButton(
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(
                                          minWidth: 36,
                                          minHeight: 36,
                                        ),
                                        icon: const Icon(
                                          Icons.delete_outline,
                                          color: Colors.red,
                                        ),
                                        onPressed: () => _showDeleteDialog(
                                          context,
                                          entry,
                                          hoursProvider,
                                        ),
                                      ),
                                    ],
                                  ),
                                  subtitle:
                                      entry.notes != null &&
                                          entry.notes!.isNotEmpty
                                      ? Padding(
                                          padding: const EdgeInsets.only(
                                            top: 4,
                                          ),
                                          child: Text(
                                            entry.notes!,
                                            style: Theme.of(
                                              context,
                                            ).textTheme.bodySmall,
                                          ),
                                        )
                                      : null,
                                ),
                              );
                            }),
                        ],
                      ),
                    );
                  },
                ),

                const SizedBox(height: 24),
              ],
            ),
          );
        },
      ),
    );
  }
}
