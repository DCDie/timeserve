import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../providers/visits_provider.dart';
import '../../models/visit.dart';
import '../../widgets/content_width.dart';
import '../../widgets/unsaved_changes_guard.dart';
import '../../widgets/custom_app_bar.dart';

class EditVisitScreen extends StatefulWidget {
  final Visit visit;

  const EditVisitScreen({super.key, required this.visit});

  @override
  State<EditVisitScreen> createState() => _EditVisitScreenState();
}

class _EditVisitScreenState extends State<EditVisitScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _personNameController;
  late TextEditingController _notesController;
  late DateTime _selectedDate;
  late bool _isReturnVisit;
  late bool _isStudy;

  @override
  void initState() {
    super.initState();
    _personNameController = TextEditingController(
      text: widget.visit.personName,
    );
    _notesController = TextEditingController(text: widget.visit.notes ?? '');
    _selectedDate = widget.visit.date;
    _isReturnVisit = widget.visit.isReturnVisit;
    _isStudy = widget.visit.isStudy;
    if (_isReturnVisit && _isStudy) {
      _isStudy = false;
    }
  }

  @override
  void dispose() {
    _personNameController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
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
      final updatedVisit = Visit(
        id: widget.visit.id,
        date: _selectedDate,
        personName: _personNameController.text,
        notes: _notesController.text.isEmpty ? null : _notesController.text,
        isReturnVisit: _isReturnVisit,
        isStudy: _isStudy,
        houseId: widget.visit.houseId,
        territoryId: widget.visit.territoryId,
        territoryFieldNumberSnapshot: widget.visit.territoryFieldNumberSnapshot,
        houseLabelSnapshot: widget.visit.houseLabelSnapshot,
        visitSource: widget.visit.visitSource,
        phone: widget.visit.phone,
        nextMeeting: widget.visit.nextMeeting,
      );

      await context.read<VisitsProvider>().updateVisit(updatedVisit);

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Посещение успешно обновлено')),
        );
      }
    }
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Удалить посещение?'),
        content: const Text(
          'Вы уверены, что хотите удалить это посещение? Все записи также будут удалены.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Отмена'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              'Удалить',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await context.read<VisitsProvider>().deleteVisit(widget.visit.id);
      if (mounted) {
        // true — сигнал карточке закрыться вслед за формой.
        Navigator.pop(context, true);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Посещение удалено')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return UnsavedChangesGuard(
      listenables: [_personNameController, _notesController],
      isDirty: () =>
          _personNameController.text != widget.visit.personName ||
          _notesController.text != (widget.visit.notes ?? '') ||
          _selectedDate != widget.visit.date ||
          _isReturnVisit != widget.visit.isReturnVisit ||
          _isStudy != (widget.visit.isStudy && !widget.visit.isReturnVisit),
      child: Scaffold(
        appBar: CustomAppBar(
          title: 'Правка посещения',
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            tooltip: 'Назад',
            onPressed: () => Navigator.maybePop(context),
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.delete_outline),
            tooltip: 'Удалить посещение',
              onPressed: _delete,
            ),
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
                // Date picker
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

                // Person name
                TextFormField(
                  controller: _personNameController,
                  decoration: InputDecoration(
                    labelText: 'Имя человека',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    prefixIcon: const Icon(Icons.person),
                  ),
                  textInputAction: TextInputAction.next,
                  keyboardType: TextInputType.text,
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Введите имя';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // Return visit toggle
                SwitchListTile(
                  title: const Text('Повторное посещение'),
                  value: _isReturnVisit,
                  onChanged: (value) {
                    setState(() {
                      _isReturnVisit = value;
                      if (value) {
                        _isStudy = false;
                      }
                    });
                  },
                ),

                // Study toggle
                SwitchListTile(
                  title: const Text('Изучение'),
                  value: _isStudy,
                  onChanged: (value) {
                    setState(() {
                      _isStudy = value;
                      if (value) {
                        _isReturnVisit = false;
                      }
                    });
                  },
                ),
                const SizedBox(height: 16),

                // Notes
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
                  maxLines: 4,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
