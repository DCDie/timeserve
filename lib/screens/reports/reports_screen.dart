import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../providers/settings_provider.dart';
import '../../services/storage_service.dart';
import '../../widgets/custom_app_bar.dart';
import '../../utils/time_formatter.dart';

class ReportsScreen extends StatelessWidget {
  const ReportsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final storageService = context.read<StorageService>();

    return Scaffold(
      appBar: CustomAppBar(
        title: 'Отчёты',
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Consumer<SettingsProvider>(
        builder: (context, settingsProvider, child) {
          final monthlyHours = storageService.getMonthlyHours();
          final monthlyStudies = storageService.getMonthlyEffectiveStudies();
          final monthlyNotes = storageService.getMonthlyManualNotes();
          final goalHours = settingsProvider.monthlyHourGoal;

          // Get all unique months and sort them (newest first)
          final allMonths = storageService.getMonthlyReportMonthKeys();

          final sortedMonths = allMonths.toList()
            ..sort((a, b) => b.compareTo(a));

          if (sortedMonths.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.description_outlined,
                      size: 80,
                      color: Colors.grey.shade400,
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'Нет данных для отображения',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: sortedMonths.length,
            itemBuilder: (context, index) {
              final monthKey = sortedMonths[index];
              final parts = monthKey.split('-');
              final year = int.parse(parts[0]);
              final month = int.parse(parts[1]);

              final hours = monthlyHours[monthKey] ?? 0.0;
              final studies = monthlyStudies[monthKey] ?? 0;
              final hourCredit = storageService.getCreditHoursForMonth(
                year,
                month,
              );
              final note = monthlyNotes[monthKey] ?? '';

              final monthName = DateFormat(
                'LLLL yyyy',
                'ru',
              ).format(DateTime(year, month));
              final capitalizedMonth =
                  monthName[0].toUpperCase() + monthName.substring(1);

              String hoursDisplay;
              Color? hoursColor;

              if (goalHours == null) {
                hoursDisplay = TimeFormatter.formatHoursWithLabel(hours);
                hoursColor = null;
              } else {
                final remaining = goalHours - hours;
                hoursDisplay =
                    '${TimeFormatter.formatHoursToTime(hours)} / ${TimeFormatter.formatHoursToTime(goalHours.toDouble())}';
                if (remaining > 0) {
                  hoursDisplay +=
                      ' (осталось ${TimeFormatter.formatHoursToTime(remaining.toDouble())})';
                  hoursColor = Colors.orange;
                } else {
                  hoursDisplay += ' (норма выполнена)';
                  hoursColor = Colors.green;
                }
              }

              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: ExpansionTile(
                  title: Text(
                    capitalizedMonth,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(TimeFormatter.formatHoursWithLabel(hours)),
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildStatRow(
                            context,
                            Icons.access_time,
                            'Часы',
                            hoursDisplay,
                            hoursColor,
                          ),
                          const SizedBox(height: 12),
                          _buildStatRow(
                            context,
                            Icons.school,
                            'Изучения',
                            '$studies',
                            null,
                          ),
                          const SizedBox(height: 12),
                          _buildStatRow(
                            context,
                            Icons.workspace_premium_outlined,
                            'Кредит часов (ДХД)',
                            TimeFormatter.formatHoursToTime(hourCredit),
                            null,
                          ),
                          const SizedBox(height: 12),
                          _buildNoteRow(context, note),
                          if (goalHours != null) ...[
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color:
                                    hoursColor?.withValues(alpha: 0.1) ??
                                    Colors.grey.shade100,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    hours > goalHours
                                        ? Icons.check_circle
                                        : Icons.info_outline,
                                    color: hoursColor ?? Colors.grey.shade600,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      hours >= goalHours
                                          ? 'Норма выполнена'
                                          : 'Осталось ${TimeFormatter.formatHoursToTime((goalHours - hours).toDouble())}',
                                      style: TextStyle(
                                        color:
                                            hoursColor ?? Colors.grey.shade700,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildStatRow(
    BuildContext context,
    IconData icon,
    String label,
    String value,
    Color? valueColor,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Icon(
          icon,
          size: 24,
          color: valueColor ?? Theme.of(context).colorScheme.primary,
        ),
        const SizedBox(width: 12),
        Text(label, style: Theme.of(context).textTheme.bodyLarge),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            softWrap: true,
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              fontWeight: FontWeight.bold,
              color: valueColor,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildNoteRow(BuildContext context, String note) {
    final displayNote = note.isEmpty ? '—' : note;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          Icons.sticky_note_2_outlined,
          size: 24,
          color: Theme.of(context).colorScheme.primary,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            'Примечание: $displayNote',
            style: Theme.of(context).textTheme.bodyLarge,
          ),
        ),
      ],
    );
  }
}
