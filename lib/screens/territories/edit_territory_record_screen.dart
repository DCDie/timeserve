import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../models/territory_record.dart';
import '../../providers/territory_records_provider.dart';
import '../../widgets/custom_app_bar.dart';
import '../../widgets/content_width.dart';
import '../../widgets/unsaved_changes_guard.dart';

class EditTerritoryRecordScreen extends StatefulWidget {
  final TerritoryRecord record;

  const EditTerritoryRecordScreen({super.key, required this.record});

  @override
  State<EditTerritoryRecordScreen> createState() =>
      _EditTerritoryRecordScreenState();
}

class _EditTerritoryRecordScreenState extends State<EditTerritoryRecordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _notesController = TextEditingController();
  late DateTime _selectedDate;

  @override
  void initState() {
    super.initState();
    _selectedDate = widget.record.date;
    _notesController.text = widget.record.notes ?? '';
  }

  bool get _isDirty =>
      _notesController.text != (widget.record.notes ?? '') ||
      _selectedDate != widget.record.date;

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _selectDate(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  Future<void> _save() async {
    if (_formKey.currentState!.validate()) {
      final updatedRecord = TerritoryRecord(
        id: widget.record.id,
        date: _selectedDate,
        territoryId: widget.record.territoryId,
        notes: _notesController.text.isEmpty ? null : _notesController.text,
      );

      await context.read<TerritoryRecordsProvider>().updateTerritoryRecord(
        updatedRecord,
      );

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Запись обновлена')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return UnsavedChangesGuard(
      listenables: [_notesController],
      isDirty: () => _isDirty,
      child: Scaffold(
        appBar: CustomAppBar(
          title: 'Правка записи',
          leading: IconButton(
            tooltip: 'Назад',
            icon: const Icon(Icons.arrow_back),
            onPressed: () => Navigator.maybePop(context),
          ),
          actions: [
            IconButton(
              tooltip: 'Сохранить',
              icon: const Icon(Icons.check),
              onPressed: _save,
            ),
          ],
        ),
        body: ContentWidth(
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Semantics(
                  button: true,
                  child: InkWell(
                    onTap: () => _selectDate(context),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: Theme.of(context).colorScheme.outline,
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.calendar_today),
                          const SizedBox(width: 12),
                          Text(
                            DateFormat('dd.MM.yyyy').format(_selectedDate),
                            style: Theme.of(context).textTheme.bodyLarge,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _notesController,
                  decoration: InputDecoration(
                    labelText: 'Примечание',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  textInputAction: TextInputAction.newline,
                  keyboardType: TextInputType.multiline,
                  maxLines: 6,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
