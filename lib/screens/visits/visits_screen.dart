import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/visit.dart';
import '../../models/visit_record.dart';
import '../../providers/visit_records_provider.dart';
import '../../providers/visits_provider.dart';
import '../../services/storage_service.dart';
import '../../widgets/ios_glass.dart';
import '../../widgets/content_width.dart';
import '../../widgets/custom_app_bar.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/search_field.dart';
import '../../widgets/status_label.dart';
import 'add_visit_screen.dart';
import 'talk_sheet.dart';
import 'visit_common.dart';
import 'visit_detail_screen.dart';

/// «Давно не были» — больше стольких дней без разговора.
const _staleDays = 21;

enum _Filter {
  all('Все'),
  study('Изучения'),
  repeat('Повторные'),
  territory('Из участка'),
  stale('Давно не были');

  const _Filter(this.label);
  final String label;
}

class VisitsScreen extends StatefulWidget {
  const VisitsScreen({super.key});

  @override
  State<VisitsScreen> createState() => _VisitsScreenState();
}

class _VisitsScreenState extends State<VisitsScreen> {
  final _search = TextEditingController();
  _Filter _filter = _Filter.all;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _add() => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => const AddVisitScreen()),
  );

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<VisitsProvider>();
    return Scaffold(
      appBar: const CustomAppBar(title: 'Посещения'),
      body: ContentWidth(child: _body(context, provider)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _add,
        tooltip: 'Добавить посещение',
        icon: const Icon(Icons.person_add),
        label: const Text('Новый'),
      ),
    );
  }

  Widget _body(BuildContext context, VisitsProvider provider) {
    if (provider.isLoading) {
      return const Center(child: LoadingIndicator());
    }
    if (provider.visits.isEmpty) {
      return EmptyState(
        icon: Icons.people_outline,
        message:
            'Следите за своими повторными\nпосещениями и изучениями,\nпосещая их.',
        actionLabel: 'Добавить посещение',
        onAction: _add,
      );
    }

    // Записи читаются одним проходом на всю перестройку списка;
    // watch перестраивает его после добавления или правки записи.
    context.watch<VisitRecordsProvider>();
    final storage = context.read<StorageService>();
    final latest = <String, VisitRecord>{};
    final recordNotes = <String, StringBuffer>{};
    for (final r in storage.getAllVisitRecords()) {
      final known = latest[r.visitId];
      if (known == null || r.date.isAfter(known.date)) latest[r.visitId] = r;
      (recordNotes[r.visitId] ??= StringBuffer()).writeln(r.notes ?? '');
    }
    DateTime lastDate(Visit v) => latest[v.id]?.date ?? v.date;
    final sources = {
      for (final v in provider.visits) v.id: storage.getVisitSourceLabel(v),
    };

    final query = _search.text.trim().toLowerCase();
    final now = DateTime.now();
    bool matches(Visit v) {
      final passes = switch (_filter) {
        _Filter.all => true,
        _Filter.study => v.isStudy,
        _Filter.repeat => v.isReturnVisit,
        _Filter.territory => sources[v.id] != null,
        _Filter.stale => daysBetween(lastDate(v), now) > _staleDays,
      };
      return passes &&
          (query.isEmpty ||
              [
                v.personName,
                v.notes,
                v.phone,
                sources[v.id],
                recordNotes[v.id]?.toString(),
              ].nonNulls.join('\n').toLowerCase().contains(query));
    }

    // Ближайшие встречи сверху; прошедшая встреча порядок не меняет.
    final visits = provider.visits.where(matches).toList()
      ..sort((a, b) {
        final soonA = isUpcoming(a.nextMeeting) ? a.nextMeeting : null;
        final soonB = isUpcoming(b.nextMeeting) ? b.nextMeeting : null;
        if (soonA != null && soonB != null) {
          final order = soonA.compareTo(soonB);
          if (order != 0) return order;
        } else if (soonA != null || soonB != null) {
          return soonA != null ? -1 : 1;
        }
        return lastDate(b).compareTo(lastDate(a));
      });

    return ListView.builder(
      // Снизу место под кнопку «Новый».
      padding: EdgeInsets.only(bottom: 96 + tabBarInset(context)),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      itemCount: visits.isEmpty ? 2 : visits.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) return _header();
        if (visits.isEmpty) return _notFound();
        final visit = visits[index - 1];
        final note = latest[visit.id]?.notes;
        return _VisitRow(
          key: ValueKey(visit.id),
          visit: visit,
          preview: note != null && note.isNotEmpty ? note : visit.notes,
          source: sources[visit.id],
          lastContact: lastDate(visit),
        );
      },
    );
  }

  Widget _header() => Column(
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: AppSearchField(
          controller: _search,
          onChanged: (_) => setState(() {}),
        ),
      ),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Row(
          children: [
            for (final filter in _Filter.values)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(filter.label),
                  selected: _filter == filter,
                  onSelected: (_) => setState(() => _filter = filter),
                ),
              ),
          ],
        ),
      ),
    ],
  );

  Widget _notFound() => Padding(
    padding: const EdgeInsets.all(32),
    child: Column(
      children: [
        const Text('Никого не нашли'),
        TextButton(
          onPressed: () => setState(() {
            _search.clear();
            _filter = _Filter.all;
          }),
          child: const Text('Сбросить'),
        ),
      ],
    ),
  );
}

class _VisitRow extends StatelessWidget {
  final Visit visit;
  final String? preview;
  final String? source;
  final DateTime lastContact;

  const _VisitRow({
    super.key,
    required this.visit,
    required this.preview,
    required this.source,
    required this.lastContact,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final muted = TextStyle(color: colors.onSurfaceVariant);
    final meeting = visit.nextMeeting;
    final name = visit.personName;
    return Row(
      children: [
        Expanded(
          child: InkWell(
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => VisitDetailScreen(visit: visit),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 4, 8),
              child: Row(
                children: [
                  ExcludeSemantics(
                    child: CircleAvatar(
                      backgroundColor: colors.primaryContainer,
                      foregroundColor: colors.onPrimaryContainer,
                      child: visit.isStudy || name.isEmpty
                          ? const Icon(Icons.menu_book)
                          : Text(
                              name.characters.first.toUpperCase(),
                              textScaler: TextScaler.noScaling,
                            ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(name, style: theme.textTheme.bodyLarge),
                        if (preview != null && preview!.isNotEmpty)
                          Text(
                            preview!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: muted,
                          ),
                        if (source != null) Text(source!, style: muted),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            StatusLabel(visitStatus(visit)),
                            Text(agoLabel(lastContact), style: muted),
                          ],
                        ),
                        if (meeting != null)
                          Text(
                            meetingLabel(meeting),
                            style: TextStyle(
                              color: isUpcoming(meeting)
                                  ? colors.primary
                                  : colors.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        IconButton(
          tooltip: 'Записать разговор: $name',
          icon: const Icon(Icons.edit_note),
          onPressed: () => showTalkSheet(context, visit: visit),
        ),
        const SizedBox(width: 4),
      ],
    );
  }
}
