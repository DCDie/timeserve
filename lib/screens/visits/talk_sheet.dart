import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/visit.dart';
import '../../models/visit_record.dart';
import '../../providers/visit_records_provider.dart';
import '../../providers/visits_provider.dart';
import '../../widgets/app_sheet.dart';
import '../../widgets/date_chips.dart';
import '../../widgets/ios_glass.dart';
import '../../widgets/row_group.dart';
import '../../widgets/search_field.dart';
import '../../widgets/status_label.dart';
import 'add_visit_screen.dart';
import 'visit_common.dart';

/// Записать разговор. Без [visit] сначала выбирают человека или создают нового.
Future<void> showTalkSheet(BuildContext context, {Visit? visit}) =>
    showAppSheet<void>(context, builder: (_) => _TalkSheet(visit: visit));

/// Правка записанного разговора в том же листе.
Future<void> showTalkRecordSheet(
  BuildContext context, {
  required Visit visit,
  required VisitRecord record,
}) => showAppSheet<void>(
  context,
  builder: (_) => _TalkSheet(visit: visit, record: record),
);

class _TalkSheet extends StatefulWidget {
  final Visit? visit;
  final VisitRecord? record;

  const _TalkSheet({this.visit, this.record});

  @override
  State<_TalkSheet> createState() => _TalkSheetState();
}

class _TalkSheetState extends State<_TalkSheet> {
  late Visit? _visit = widget.visit;
  late final _notes = TextEditingController(text: widget.record?.notes ?? '');
  final _search = TextEditingController();
  late final DateTime _initialDate = widget.record?.date ?? DateTime.now();
  late DateTime _date = _initialDate;
  DateTime? _meeting;
  bool _saving = false;

  @override
  void dispose() {
    _notes.dispose();
    _search.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final record = widget.record;
    final text = _notes.text;
    if (_saving) return;
    _saving = true;
    final records = context.read<VisitRecordsProvider>();
    final visits = context.read<VisitsProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final visit = _visit!;
    final saved = VisitRecord(
      id: record?.id,
      date: _date,
      visitId: visit.id,
      notes: text.isEmpty ? null : text,
    );
    if (record != null) {
      await records.updateRecord(saved);
    } else {
      await records.addRecord(saved);
      final old = visit.nextMeeting;
      // Сегодняшняя и прошедшая встреча этим разговором состоялась.
      final next =
          _meeting ??
          (old != null && daysBetween(DateTime.now(), old) > 0 ? old : null);
      if (next != old) {
        visit.nextMeeting = next;
        await visits.updateVisit(visit);
      }
    }
    navigator.pop();
    messenger.showSnackBar(const SnackBar(content: Text('Разговор записан')));
  }

  Future<void> _delete() async {
    final record = widget.record!;
    final records = context.read<VisitRecordsProvider>();
    final messenger = ScaffoldMessenger.of(context);
    Navigator.pop(context);
    await deleteRecordWithUndo(records, messenger, record);
  }

  Future<void> _newPerson() async {
    final created = await Navigator.push<Object?>(
      context,
      MaterialPageRoute(builder: (_) => const AddVisitScreen()),
    );
    if (created is Visit && mounted) setState(() => _visit = created);
  }

  @override
  Widget build(BuildContext context) {
    final visit = _visit;
    return AppSheet(
      title: widget.record != null
          ? 'Правка разговора'
          : visit == null
          ? 'Разговор'
          : 'Разговор: ${visit.personName}',
      listenables: [_notes],
      isDirty: () =>
          _notes.text != (widget.record?.notes ?? '') ||
          _date != _initialDate ||
          _meeting != null,
      footer: visit == null
          ? null
          : FilledButton(onPressed: _save, child: const Text('Сохранить')),
      children: visit == null ? _chooser(context) : _form(context),
    );
  }

  List<Widget> _chooser(BuildContext context) {
    final query = _search.text.trim().toLowerCase();
    final people = [
      for (final v in context.watch<VisitsProvider>().visits)
        if (v.personName.toLowerCase().contains(query)) v,
    ];
    final colors = Theme.of(context).colorScheme;
    return [
      RowCard(
        isFirst: true,
        isLast: true,
        padding: EdgeInsets.zero,
        child: ListTile(
          leading: const Icon(Icons.person_add),
          title: const Text('Новый человек'),
          onTap: _newPerson,
        ),
      ),
      if (isIos) const SizedBox(height: 12),
      AppSearchField(controller: _search, onChanged: (_) => setState(() {})),
      if (isIos) const SizedBox(height: 12),
      // Своя высота, чтобы сотни людей строились по мере прокрутки.
      SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.45,
        child: people.isEmpty
            ? const Center(child: Text('Никого не нашли'))
            : ListView.builder(
                padding: isIos ? EdgeInsets.zero : null,
                itemCount: people.length,
                itemBuilder: (context, i) {
                  final status = visitStatus(people[i]);
                  return RowCard(
                    isFirst: i == 0,
                    isLast: i == people.length - 1,
                    padding: EdgeInsets.zero,
                    child: ListTile(
                      title: Text(people[i].personName),
                      subtitle: Text(status.label),
                      leading: Icon(
                        status.icon,
                        color: isIos ? status.foreground(colors) : null,
                      ),
                      onTap: () => setState(() => _visit = people[i]),
                    ),
                  );
                },
              ),
      ),
    ];
  }

  List<Widget> _form(BuildContext context) {
    final meeting = _meeting;
    return [
      DateChips(value: _date, onChanged: (d) => setState(() => _date = d)),
      const SizedBox(height: 16),
      TextField(
        controller: _notes,
        decoration: const InputDecoration(labelText: 'Что обсудили'),
        textCapitalization: TextCapitalization.sentences,
        keyboardType: TextInputType.multiline,
        minLines: 4,
        maxLines: 8,
      ),
      if (widget.record == null) ...[
        const SizedBox(height: 16),
        Text(
          meeting == null
              ? 'Следующая встреча (необязательно)'
              : 'Следующая встреча: ${dayLabel(meeting)}',
        ),
        MeetingChips(
          value: meeting,
          onChanged: (d) => setState(() => _meeting = d),
        ),
      ] else
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: _delete,
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            icon: const Icon(Icons.delete_outline),
            label: const Text('Удалить запись'),
          ),
        ),
    ];
  }
}
