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
import '../../widgets/empty_state.dart';
import 'add_visit_screen.dart';
import 'visit_detail_screen.dart';
import 'visit_tag.dart';

class VisitsScreen extends StatelessWidget {
  const VisitsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: CustomAppBar(
        title: 'Посещения',
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: 'Добавить посещение',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const AddVisitScreen()),
              );
            },
          ),
        ],
      ),
      body: ContentWidth(
        child: Consumer<VisitsProvider>(
          builder: (context, visitsProvider, child) {
            if (visitsProvider.isLoading) {
              return const Center(child: CircularProgressIndicator());
            }

            if (visitsProvider.visits.isEmpty) {
              return EmptyState(
                icon: Icons.people_outline,
                message:
                    'Следите за своими повторными\nпосещениями и изучениями,\nпосещая их.',
                actionLabel: 'Добавить посещение',
                onAction: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const AddVisitScreen(),
                    ),
                  );
                },
              );
            }

            // Записи читаются одним проходом на всю перестройку списка;
            // watch перестраивает его после добавления или правки записи.
            context.watch<VisitRecordsProvider>();
            final lastRecord = <String, DateTime>{};
            for (final r in context.read<StorageService>().getAllVisitRecords()) {
              final known = lastRecord[r.visitId];
              if (known == null || r.date.isAfter(known)) {
                lastRecord[r.visitId] = r.date;
              }
            }
            DateTime lastDate(Visit v) => lastRecord[v.id] ?? v.date;
            final visits = [...visitsProvider.visits]
              ..sort((a, b) => lastDate(b).compareTo(lastDate(a)));
            final colors = Theme.of(context).colorScheme;

            return ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: visits.length,
              itemBuilder: (context, index) {
                final visit = visits[index];
                final isFromHouse = visit.visitSource == VisitSource.house;
                final hasBadges =
                    visit.isReturnVisit || visit.isStudy || isFromHouse;
                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: visit.isReturnVisit || visit.isStudy
                          ? colors.primary
                          : colors.surfaceContainerHighest,
                      child: Icon(
                        visit.isStudy ? Icons.school : Icons.person,
                        color: visit.isReturnVisit || visit.isStudy
                            ? colors.onPrimary
                            : colors.onSurfaceVariant,
                      ),
                    ),
                    title: Text(visit.personName),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Последнее: ${DateFormat('dd.MM.yyyy').format(lastDate(visit))}',
                        ),
                        if (hasBadges) ...[
                          const SizedBox(height: 4),
                          Wrap(
                            spacing: 4,
                            runSpacing: 4,
                            children: [
                              if (isFromHouse)
                                VisitTag(
                                  'Из дома',
                                  background: colors.infoBackground,
                                  foreground: colors.infoText,
                                ),
                              if (visit.isReturnVisit)
                                VisitTag(
                                  'Повторное',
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
                      ],
                    ),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => VisitDetailScreen(visit: visit),
                        ),
                      );
                    },
                  ),
                );
              },
            );
          },
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const AddVisitScreen()),
          );
        },
        tooltip: 'Добавить посещение',
        child: const Icon(Icons.add),
      ),
    );
  }
}
