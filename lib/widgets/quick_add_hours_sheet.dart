import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/hour_entry.dart';
import '../providers/hours_provider.dart';
import '../utils/time_formatter.dart';

class QuickAddHoursSheet extends StatefulWidget {
  const QuickAddHoursSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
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
  DateTime _selectedDate = DateTime.now();
  bool _isSaving = false;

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
    setState(() => _isSaving = true);

    try {
      var hours = 0.0;
      final hoursText = _hoursController.text.trim();
      if (hoursText.isNotEmpty) {
        final parsed = TimeFormatter.parseHoursInput(hoursText);
        if (parsed == null || parsed < 0) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Некорректные часы (например 1:15 или 1.25)'),
            ),
          );
          return;
        }
        hours = parsed;
      }

      var creditHours = 0.0;
      final creditText = _creditController.text.trim();
      if (creditText.isNotEmpty) {
        final parsed = TimeFormatter.parseHoursInput(creditText);
        if (parsed == null || parsed < 0) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Некорректный ДХД (например 1:30 или 1.5)'),
            ),
          );
          return;
        }
        creditHours = parsed;
      }

      if (hours <= 0 && creditHours <= 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Введите часы или кредит часов (ДХД)'),
          ),
        );
        return;
      }

      final entry = HourEntry(
        date: _selectedDate,
        hours: hours,
        creditHours: creditHours,
      );
      await context.read<HoursProvider>().addHourEntry(entry);

      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Записано за ${DateFormat('dd.MM.yyyy').format(_selectedDate)}',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Не удалось сохранить: $e')));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 8,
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
                  color: Colors.grey.shade600,
                ),
              ),
              const SizedBox(height: 16),

              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: _pickDate,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey.shade300),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.calendar_today_outlined),
                        const SizedBox(width: 12),
                        Text(
                          DateFormat('dd.MM.yyyy').format(_selectedDate),
                          style: theme.textTheme.bodyLarge,
                        ),
                        const Spacer(),
                        Icon(
                          Icons.arrow_drop_down,
                          color: Colors.grey.shade600,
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
                keyboardType: TextInputType.text,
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
                keyboardType: TextInputType.text,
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

              FilledButton.icon(
                onPressed: _isSaving ? null : _save,
                icon: _isSaving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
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
  }
}
