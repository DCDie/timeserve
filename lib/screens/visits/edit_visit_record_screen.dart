import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../models/visit_record.dart';
import '../../providers/visit_records_provider.dart';
import '../../widgets/content_width.dart';
import '../../widgets/unsaved_changes_guard.dart';
import '../../widgets/custom_app_bar.dart';

class EditVisitRecordScreen extends StatefulWidget {
  final VisitRecord record;

  const EditVisitRecordScreen({super.key, required this.record});

  @override
  State<EditVisitRecordScreen> createState() => _EditVisitRecordScreenState();
}

class _EditVisitRecordScreenState extends State<EditVisitRecordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _notesController = TextEditingController();
  late DateTime _selectedDate;

  @override
  void initState() {
    super.initState();
    _selectedDate = widget.record.date;
    _notesController.text = widget.record.notes ?? '';
  }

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
      final updatedRecord = VisitRecord(
        id: widget.record.id,
        date: _selectedDate,
        visitId: widget.record.visitId,
        notes: _notesController.text.isEmpty ? null : _notesController.text,
      );

      await context.read<VisitRecordsProvider>().updateRecord(updatedRecord);

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Запись успешно обновлена')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return UnsavedChangesGuard(
      listenables: [_notesController],
      isDirty: () =>
          _notesController.text != (widget.record.notes ?? '') ||
          _selectedDate != widget.record.date,
      child: Scaffold(
        appBar: CustomAppBar(
          title: 'Правка записи',
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            tooltip: 'Назад',
            onPressed: () => Navigator.maybePop(context),
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.check),
              tooltip: 'Сохранить',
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
                          Expanded(
                            child: Text(
                              DateFormat('dd.MM.yyyy').format(_selectedDate),
                              style: Theme.of(context).textTheme.bodyLarge,
                            ),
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
                    hintText: 'Опишите, что произошло во время посещения',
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
