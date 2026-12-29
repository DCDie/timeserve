import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../models/visit.dart';
import '../../providers/visits_provider.dart';
import '../../widgets/custom_app_bar.dart';
import '../../widgets/empty_state.dart';
import 'add_visit_screen.dart';
import 'visit_detail_screen.dart';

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
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const AddVisitScreen()),
              );
            },
          ),
        ],
      ),
      body: Consumer<VisitsProvider>(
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

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: visitsProvider.visits.length,
            itemBuilder: (context, index) {
              final visit = visitsProvider.visits[index];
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
                        ? Theme.of(context).colorScheme.primary
                        : Colors.grey.shade300,
                    child: Icon(
                      visit.isStudy ? Icons.school : Icons.person,
                      color: visit.isReturnVisit || visit.isStudy
                          ? Colors.white
                          : Colors.grey.shade600,
                    ),
                  ),
                  title: Text(visit.personName),
                  subtitle: Text(DateFormat('dd.MM.yyyy').format(visit.date)),
                  trailing: hasBadges
                      ? Wrap(
                          spacing: 4,
                          children: [
                            if (isFromHouse)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.blue.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Text(
                                  'Из дома',
                                  style: TextStyle(
                                    color: Colors.blue,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            if (visit.isReturnVisit)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.primary.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  'Повторное',
                                  style: TextStyle(
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.primary,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            if (visit.isStudy)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.green.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  'Изучение',
                                  style: const TextStyle(
                                    color: Colors.green,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                          ],
                        )
                      : null,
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
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const AddVisitScreen()),
          );
        },
        child: const Icon(Icons.add),
      ),
    );
  }
}
