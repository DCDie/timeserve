import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/territory_record.dart';
import '../../providers/territory_records_provider.dart';
import '../../widgets/app_sheet.dart';
import '../../widgets/date_chips.dart';
import '../../widgets/undo_snack_bar.dart';

/// Новая запись участка или правка существующей.
Future<void> showTerritoryRecordSheet(
  BuildContext context, {
  required String territoryId,
  TerritoryRecord? record,
}) async {
  final provider = context.read<TerritoryRecordsProvider>();
  final messenger = ScaffoldMessenger.of(context);
  final delete = await showAppSheet<bool>(
    context,
    builder: (_) => _RecordSheet(territoryId: territoryId, record: record),
  );
  if (delete != true || record == null) return;
  await deleteRecordWithUndo(provider, messenger, record);
}

/// Удаляет запись и предлагает «Отменить».
Future<void> deleteRecordWithUndo(
  TerritoryRecordsProvider provider,
  ScaffoldMessengerState messenger,
  TerritoryRecord record,
) async {
  await provider.deleteTerritoryRecord(record.id, record.territoryId);
  showUndoSnackBar(
    messenger,
    'Запись удалена',
    () => provider.addTerritoryRecord(record),
  );
}

class _RecordSheet extends StatefulWidget {
  final String territoryId;
  final TerritoryRecord? record;

  const _RecordSheet({required this.territoryId, this.record});

  @override
  State<_RecordSheet> createState() => _RecordSheetState();
}

class _RecordSheetState extends State<_RecordSheet> {
  late final _notes = TextEditingController(text: widget.record?.notes ?? '');
  late final DateTime _initialDate = DateUtils.dateOnly(
    widget.record?.date ?? DateTime.now(),
  );
  late DateTime _date = _initialDate;

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final record = TerritoryRecord(
      id: widget.record?.id,
      territoryId: widget.territoryId,
      date: _date,
      notes: _notes.text.isEmpty ? null : _notes.text,
    );
    final provider = context.read<TerritoryRecordsProvider>();
    Navigator.pop(context);
    widget.record == null
        ? await provider.addTerritoryRecord(record)
        : await provider.updateTerritoryRecord(record);
  }

  @override
  Widget build(BuildContext context) {
    return AppSheet(
      title: widget.record == null ? 'Запись участка' : 'Правка записи',
      isDirty: () =>
          _notes.text != (widget.record?.notes ?? '') || _date != _initialDate,
      listenables: [_notes],
      footer: FilledButton(onPressed: _save, child: const Text('Сохранить')),
      children: [
        DateChips(value: _date, onChanged: (d) => setState(() => _date = d)),
        const SizedBox(height: 16),
        TextField(
          controller: _notes,
          minLines: 3,
          maxLines: 6,
          keyboardType: TextInputType.multiline,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'Запись'),
        ),
        if (widget.record != null)
          TextButton.icon(
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
              minimumSize: const Size.fromHeight(48),
            ),
            onPressed: () => Navigator.pop(context, true),
            icon: const Icon(Icons.delete_outline),
            label: const Text('Удалить запись'),
          ),
      ],
    );
  }
}
