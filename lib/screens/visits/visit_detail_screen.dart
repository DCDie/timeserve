import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../models/visit.dart';
import '../../providers/visit_records_provider.dart';
import '../../providers/visits_provider.dart';
import '../../services/storage_service.dart';
import '../../utils/status_colors.dart';
import '../../widgets/content_width.dart';
import '../../widgets/custom_app_bar.dart';
import 'add_visit_record_screen.dart';
import 'edit_visit_screen.dart';
import 'edit_visit_record_screen.dart';
import 'visit_tag.dart';

class VisitDetailScreen extends StatefulWidget {
  final Visit visit;

  const VisitDetailScreen({super.key, required this.visit});

  @override
  State<VisitDetailScreen> createState() => _VisitDetailScreenState();
}

class _VisitDetailScreenState extends State<VisitDetailScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<VisitRecordsProvider>().loadRecordsForVisit(widget.visit.id);
    });
  }

  @override
  Widget build(BuildContext context) {
    // Свежие данные берём из провайдера по id; widget.visit остаётся
    // запасным на время закрытия после удаления.
    final visit = context.watch<VisitsProvider>().visits.firstWhere(
      (v) => v.id == widget.visit.id,
      orElse: () => widget.visit,
    );
    final isFromHouse = visit.visitSource == VisitSource.house;
    final recordsProvider = context.watch<VisitRecordsProvider>();
    final records = recordsProvider.records
        .where((r) => r.visitId == visit.id)
        .toList();
    final lastReturnVisitDate = context
        .read<StorageService>()
        .getLastReturnVisitDate(visit.id);
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: CustomAppBar(
        title: visit.personName,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Назад',
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit),
            tooltip: 'Править',
            onPressed: () async {
              final deleted = await Navigator.push<bool>(
                context,
                MaterialPageRoute(
                  builder: (context) => EditVisitScreen(visit: visit),
                ),
              );
              if (deleted == true && context.mounted) Navigator.pop(context);
            },
          ),
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: 'Добавить запись',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => AddVisitRecordScreen(visitId: visit.id),
                ),
              );
            },
          ),
        ],
      ),
      body: ContentWidth(
        child: Builder(
          builder: (context) {
            if (recordsProvider.isLoading) {
              return const Center(child: CircularProgressIndicator());
            }

            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // Visit info card
                Card(
                  margin: EdgeInsets.zero,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              backgroundColor:
                                  visit.isReturnVisit ||
                                      visit.isStudy ||
                                      isFromHouse
                                  ? colors.primary
                                  : colors.surfaceContainerHighest,
                              child: Icon(
                                visit.isStudy ? Icons.school : Icons.person,
                                color:
                                    visit.isReturnVisit ||
                                        visit.isStudy ||
                                        isFromHouse
                                    ? colors.onPrimary
                                    : colors.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    visit.personName,
                                    style: Theme.of(context).textTheme.titleLarge
                                        ?.copyWith(fontWeight: FontWeight.bold),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Дата создания: ${DateFormat('dd.MM.yyyy').format(visit.date)}',
                                    style: Theme.of(context).textTheme.bodyMedium
                                        ?.copyWith(color: colors.mutedText),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (visit.isReturnVisit ||
                            visit.isStudy ||
                            isFromHouse) ...[
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              if (isFromHouse)
                                VisitTag(
                                  'Из дома',
                                  background: colors.infoBackground,
                                  foreground: colors.infoText,
                                ),
                              if (visit.isReturnVisit)
                                VisitTag(
                                  'Повторное посещение',
                                  background: colors.primaryContainer,
                                  foreground: colors.onPrimaryContainer,
                                ),
                              if (visit.isStudy)
                                VisitTag(
                                  'Изучение',
                                  background: colors.successBackground,
                                  foreground: colors.successText,
                                ),
                            ],
                          ),
                        ],
                        if (isFromHouse &&
                            visit.territoryFieldNumberSnapshot != null &&
                            visit.houseLabelSnapshot != null) ...[
                          const SizedBox(height: 12),
                          Text(
                            'Источник: участок ${visit.territoryFieldNumberSnapshot} / ${visit.houseLabelSnapshot}',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: colors.mutedText),
                          ),
                        ],
                        if (lastReturnVisitDate != null) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: colors.infoBackground,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.access_time,
                                  color: colors.infoText,
                                  size: 20,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Последнее повторное: ${DateFormat('dd.MM.yyyy').format(lastReturnVisitDate)}',
                                    style: TextStyle(
                                      color: colors.infoText,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        if (visit.notes != null && visit.notes!.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Text(
                            'Примечание:',
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            visit.notes!,
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 24),

                // Records section
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'ЗАПИСИ',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: colors.mutedText,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) =>
                                AddVisitRecordScreen(visitId: visit.id),
                          ),
                        );
                      },
                      icon: const Icon(Icons.add),
                      label: const Text('Добавить запись'),
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                if (records.isEmpty)
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32.0),
                      child: Column(
                        children: [
                          Icon(
                            Icons.note_add_outlined,
                            size: 64,
                            color: colors.outline,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'Нет записей',
                            style: Theme.of(context).textTheme.bodyLarge
                                ?.copyWith(color: colors.mutedText),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Добавьте первую запись о посещении',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: colors.mutedText),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  ...records.map(
                    (record) => Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: Theme.of(
                            context,
                          ).colorScheme.primary.withValues(alpha: 0.1),
                          child: Icon(
                            Icons.calendar_today,
                            color: Theme.of(context).colorScheme.primary,
                            size: 20,
                          ),
                        ),
                        title: Text(
                          DateFormat('dd.MM.yyyy').format(record.date),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: record.notes != null && record.notes!.isNotEmpty
                            ? Text(record.notes!)
                            : null,
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) =>
                                  EditVisitRecordScreen(record: record),
                            ),
                          );
                        },
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline),
                          tooltip: 'Удалить запись',
                          onPressed: () {
                            showDialog(
                              context: context,
                              builder: (context) => AlertDialog(
                                title: const Text('Удалить запись?'),
                                content: const Text(
                                  'Вы уверены, что хотите удалить эту запись?',
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(context),
                                    child: const Text('Отмена'),
                                  ),
                                  TextButton(
                                    onPressed: () {
                                      recordsProvider.deleteRecord(
                                        record.id,
                                        visit.id,
                                      );
                                      Navigator.pop(context);
                                    },
                                    child: Text(
                                      'Удалить',
                                      style: TextStyle(color: colors.error),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => AddVisitRecordScreen(visitId: visit.id),
            ),
          );
        },
        tooltip: 'Добавить запись',
        child: const Icon(Icons.add),
      ),
    );
  }
}
