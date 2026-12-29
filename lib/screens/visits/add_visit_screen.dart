import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../models/visit.dart';
import '../../providers/visits_provider.dart';
import '../../services/storage_service.dart';
import '../../widgets/content_width.dart';
import '../../widgets/unsaved_changes_guard.dart';
import '../../widgets/custom_app_bar.dart';

class AddVisitScreen extends StatefulWidget {
  final String? initialPersonName;
  final String? linkedHouseId;
  final String? linkedTerritoryId;
  final String? linkedTerritoryFieldNumber;
  final String? linkedHouseLabel;
  final VisitSource? source;

  const AddVisitScreen({
    super.key,
    this.initialPersonName,
    this.linkedHouseId,
    this.linkedTerritoryId,
    this.linkedTerritoryFieldNumber,
    this.linkedHouseLabel,
    this.source,
  });

  @override
  State<AddVisitScreen> createState() => _AddVisitScreenState();
}

class _AddVisitScreenState extends State<AddVisitScreen> {
  final _formKey = GlobalKey<FormState>();
  final _personNameController = TextEditingController();
  final _notesController = TextEditingController();
  final DateTime _initialDate = DateTime.now();
  late DateTime _selectedDate = _initialDate;
  bool _isReturnVisit = true;
  bool _isStudy = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialPersonName != null) {
      _personNameController.text = widget.initialPersonName!;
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
      final linkedHouseId = widget.linkedHouseId;
      if (linkedHouseId != null &&
          context
              .read<StorageService>()
              .getVisitsForHouse(linkedHouseId)
              .isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Для этого дома уже есть посещение')),
        );
        return;
      }

      final visit = Visit(
        date: _selectedDate,
        personName: _personNameController.text,
        notes: _notesController.text.isEmpty ? null : _notesController.text,
        isReturnVisit: _isReturnVisit,
        isStudy: _isStudy,
        houseId: widget.linkedHouseId,
        territoryId: widget.linkedTerritoryId,
        territoryFieldNumberSnapshot: widget.linkedTerritoryFieldNumber,
        houseLabelSnapshot: widget.linkedHouseLabel,
        visitSource:
            widget.source ??
            (widget.linkedHouseId != null
                ? VisitSource.house
                : VisitSource.manual),
      );

      await context.read<VisitsProvider>().addVisit(visit);

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Посещение успешно добавлено')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return UnsavedChangesGuard(
      listenables: [_personNameController, _notesController],
      isDirty: () =>
          _personNameController.text != (widget.initialPersonName ?? '') ||
          _notesController.text.isNotEmpty ||
          _selectedDate != _initialDate ||
          !_isReturnVisit ||
          _isStudy,
      child: Scaffold(
        appBar: CustomAppBar(
          title: 'Добавить посещение',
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
