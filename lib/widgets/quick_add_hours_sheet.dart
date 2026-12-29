import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/hour_entry.dart';
import '../providers/hours_provider.dart';
import '../utils/status_colors.dart';
import '../utils/time_formatter.dart';
import 'long_day_dialog.dart';
import 'unsaved_changes_guard.dart';

class QuickAddHoursSheet extends StatefulWidget {
  const QuickAddHoursSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      // Смахивание закрывает лист мимо вопроса о несохранённом.
      enableDrag: false,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => const QuickAddHoursSheet(),
    );
  }

  @override
  State<QuickAddHoursSheet> createState() => _QuickAddHoursSheetState();
}

class _QuickAddHoursSheetState extends State<QuickAddHoursSheet> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _hoursController = TextEditingController();
  final TextEditingController _creditController = TextEditingController();
  final DateTime _openedDate = DateTime.now();
  late DateTime _selectedDate = _openedDate;
  bool _isSaving = false;
  String? _errorText;

  @override
  void dispose() {
    _hoursController.dispose();
    _creditController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (picked != null && mounted) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _isSaving = true;
      _errorText = null;
    });

    try {
      var hours = 0.0;
      final hoursText = _hoursController.text.trim();
      if (hoursText.isNotEmpty) {
        final parsed = TimeFormatter.parseHoursInput(hoursText);
        if (parsed == null || parsed < 0) {
          setState(() => _errorText = 'Некорректные часы (например 1:15 или 1.25)');
          return;
        }
        hours = parsed;
      }

      var creditHours = 0.0;
      final creditText = _creditController.text.trim();
      if (creditText.isNotEmpty) {
        final parsed = TimeFormatter.parseHoursInput(creditText);
        if (parsed == null || parsed < 0) {
          setState(() => _errorText = 'Некорректный ДХД (например 1:30 или 1.5)');
          return;
        }
        creditHours = parsed;
      }

      if (hours <= 0 && creditHours <= 0) {
        setState(() => _errorText = 'Введите часы или кредит часов (ДХД)');
        return;
      }

      if (!await confirmLongDay(context, hours, creditHours) || !mounted) {
        return;
      }

      final entry = HourEntry(
        date: _selectedDate,
        hours: hours,
        creditHours: creditHours,
      );
      await context.read<HoursProvider>().addHourEntry(entry);

      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context)..clearSnackBars();
      Navigator.pop(context);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Записано за ${DateFormat('dd.MM.yyyy').format(_selectedDate)}',
          ),
        ),
      );
    } catch (e) {
      debugPrint('Error saving hour entry: $e');
      if (!mounted) return;
      setState(
        () => _errorText =
            'Не удалось сохранить. Проверьте свободное место и повторите.',
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sheet = Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 24,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 16,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Записать часы',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Отчёт за выбранный день',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.mutedText,
                ),
              ),
              const SizedBox(height: 16),

              Semantics(
                button: true,
                child: InkWell(
                  onTap: _pickDate,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      border: Border.all(color: theme.colorScheme.outlineVariant),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.calendar_today_outlined),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              DateFormat('dd.MM.yyyy').format(_selectedDate),
                              style: theme.textTheme.bodyLarge,
                            ),
                          ),
                        ),
                        Icon(
                          Icons.arrow_drop_down,
                          color: theme.colorScheme.mutedText,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              TextFormField(
                controller: _hoursController,
                decoration: InputDecoration(
                  labelText: 'Количество часов',
                  hintText: 'Необязательно, если есть ДХД',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  prefixIcon: const Icon(Icons.access_time),
                ),
                keyboardType: TextInputType.datetime,
                textInputAction: TextInputAction.next,
                validator: (value) {
                  if (value == null || value.trim().isEmpty) return null;
                  final parsed = TimeFormatter.parseHoursInput(value);
                  if (parsed == null || parsed < 0) {
                    return 'Например: 1:15 или 1.25';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),

              TextFormField(
                controller: _creditController,
                decoration: InputDecoration(
                  labelText: 'Кредит часов (ДХД)',
                  hintText: 'Необязательно',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  prefixIcon: const Icon(Icons.school_outlined),
                ),
                keyboardType: TextInputType.datetime,
                textInputAction: TextInputAction.done,
                validator: (value) {
                  if (value == null || value.trim().isEmpty) return null;
                  final parsed = TimeFormatter.parseHoursInput(value);
                  if (parsed == null || parsed < 0) {
                    return 'Например: 1:30 или 1.5';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 20),

              if (_errorText != null) ...[
                Semantics(
                  liveRegion: true,
                  child: Text(
                    _errorText!,
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ),
                const SizedBox(height: 12),
              ],

              FilledButton.icon(
                onPressed: _isSaving ? null : _save,
                icon: _isSaving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.check),
                label: const Text('Сохранить'),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return UnsavedChangesGuard(
      listenables: [_hoursController, _creditController],
      isDirty: () =>
          _selectedDate != _openedDate ||
          _hoursController.text.isNotEmpty ||
          _creditController.text.isNotEmpty,
      child: sheet,
    );
  }
}
