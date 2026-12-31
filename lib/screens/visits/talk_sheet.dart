import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/visit.dart';
import '../../models/visit_record.dart';
import '../../providers/visit_records_provider.dart';
import '../../providers/visits_provider.dart';
import '../../widgets/app_sheet.dart';
import '../../widgets/date_chips.dart';
import '../../widgets/search_field.dart';
import '../../widgets/undo_snack_bar.dart';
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
  String? _error;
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
    // Старые записи без текста должны правиться и без него.
    if (text.trim().isEmpty &&
        (record == null || (record.notes ?? '').isNotEmpty)) {
      setState(() => _error = 'Напишите пару слов о разговоре');
      return;
    }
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
    await records.deleteRecord(record.id, record.visitId);
    showUndoSnackBar(
      messenger,
      'Запись удалена',
      () => records.addRecord(record),
    );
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
    return [
      ListTile(
        leading: const Icon(Icons.person_add),
        title: const Text('Новый человек'),
        onTap: _newPerson,
      ),
      AppSearchField(controller: _search, onChanged: (_) => setState(() {})),
      // Своя высота, чтобы сотни людей строились по мере прокрутки.
      SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.45,
        child: people.isEmpty
            ? const Center(child: Text('Никого не нашли'))
            : ListView.builder(
                itemCount: people.length,
                itemBuilder: (context, i) => ListTile(
                  title: Text(people[i].personName),
                  subtitle: Text(visitStatus(people[i]).label),
                  leading: Icon(visitStatus(people[i]).icon),
                  onTap: () => setState(() => _visit = people[i]),
                ),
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
        decoration: InputDecoration(
          labelText: 'Что обсудили',
          errorText: _error,
          errorMaxLines: 3,
        ),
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
