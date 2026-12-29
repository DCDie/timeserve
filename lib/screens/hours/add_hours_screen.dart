import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../providers/hours_provider.dart';
import '../../models/hour_entry.dart';
import '../../widgets/custom_app_bar.dart';
import '../../utils/status_colors.dart';
import '../../utils/time_formatter.dart';
import '../../widgets/content_width.dart';
import '../../widgets/long_day_dialog.dart';
import '../../widgets/unsaved_changes_guard.dart';
import '../home/home_screen.dart';

class AddHoursScreen extends StatefulWidget {
  final double? initialHours;

  /// День новой записи; по умолчанию сегодня.
  final DateTime? initialDate;
  final bool navigateToVisitsAfterSave;
  final bool stopTimerOnSave;

  /// When provided the screen acts as an editor for the existing entry —
  /// fields are pre-filled with the entry's date / hours / DHD, saving
  /// calls `updateHourEntry`, and the app bar grows a delete button.
  final HourEntry? entryToEdit;

  const AddHoursScreen({
    super.key,
    this.initialHours,
    this.initialDate,
    this.navigateToVisitsAfterSave = false,
    this.stopTimerOnSave = false,
    this.entryToEdit,
  });

  @override
  State<AddHoursScreen> createState() => _AddHoursScreenState();
}

class _AddHoursScreenState extends State<AddHoursScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _hoursController;
  late final TextEditingController _creditHoursController;
  late DateTime _selectedDate;
  late final DateTime _openedDate;
  late final String _openedHours;
  late final String _openedCredit;

  bool get _isEditMode => widget.entryToEdit != null;

  @override
  void initState() {
    super.initState();
    final entry = widget.entryToEdit;
    if (entry != null) {
      _selectedDate = entry.date;
      _hoursController = TextEditingController(
        text: entry.hours > 0 ? TimeFormatter.formatHoursToTime(entry.hours) : '',
      );
      _creditHoursController = TextEditingController(
        text:
            entry.creditHours > 0 ? TimeFormatter.formatHoursToTime(entry.creditHours) : '',
      );
    } else {
      // Календарь позволяет выбрать будущий день, а выбор даты — нет.
      final now = DateTime.now();
      final date = widget.initialDate ?? now;
      _selectedDate = date.isAfter(now) || date.year < 2020 ? now : date;
      _hoursController = TextEditingController(
        text: widget.initialHours != null
            ? TimeFormatter.formatHoursToTime(widget.initialHours!)
            : '',
      );
      _creditHoursController = TextEditingController();
    }
    _openedDate = _selectedDate;
    _openedHours = _hoursController.text;
    _openedCredit = _creditHoursController.text;
  }

  bool _isDirty() =>
      _selectedDate != _openedDate ||
      _hoursController.text != _openedHours ||
      _creditHoursController.text != _openedCredit;

  @override
  void dispose() {
    _hoursController.dispose();
    _creditHoursController.dispose();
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
    if (!_formKey.currentState!.validate()) return;
    try {
      var hours = 0.0;
      final hoursText = _hoursController.text.trim();
      if (hoursText.isNotEmpty) {
        final parsed = TimeFormatter.parseHoursInput(hoursText);
        if (parsed == null || parsed < 0) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Введите корректное количество часов (например, 1:15 или 1.25)',
              ),
            ),
          );
          return;
        }
        hours = parsed;
      }

      var creditHours = 0.0;
      final creditText = _creditHoursController.text.trim();
      if (creditText.isNotEmpty) {
        final parsed = TimeFormatter.parseHoursInput(creditText);
        if (parsed == null || parsed < 0) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Введите корректный кредит часов (ДХД), например 1:30 или 1.5',
              ),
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

      if (!await confirmLongDay(context, hours, creditHours) || !mounted) {
        return;
      }

      final provider = context.read<HoursProvider>();
      final existing = widget.entryToEdit;
      if (existing != null) {
        existing
          ..date = _selectedDate
          ..hours = hours
          ..creditHours = creditHours;
        await provider.updateHourEntry(existing);
      } else {
        await provider.addHourEntry(
          HourEntry(
            date: _selectedDate,
            hours: hours,
            creditHours: creditHours,
          ),
        );
        // Только после записи: выход из формы не должен терять время таймера.
        if (widget.stopTimerOnSave) provider.stopTimer();
      }

      if (mounted) {
        final messenger = ScaffoldMessenger.of(context)..clearSnackBars();
        Navigator.pop(context);
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              _isEditMode ? 'Запись обновлена' : 'Часы успешно добавлены',
            ),
          ),
        );

        // Navigate to visits tab if requested (only for new entries from
        // the timer flow).
        if (!_isEditMode && widget.navigateToVisitsAfterSave) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            HomeScreen.changeTab(1);
          });
        }
      }
    } catch (e) {
      debugPrint('Error saving hour entry: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Не удалось сохранить. Проверьте свободное место и повторите.',
            ),
          ),
        );
      }
    }
  }

  Future<void> _confirmDelete() async {
    final entry = widget.entryToEdit;
    if (entry == null) return;
    final hoursLabel = TimeFormatter.formatHoursToTime(entry.hours);
    final creditLabel = entry.creditHours > 0
        ? ', ДХД ${TimeFormatter.formatHoursToTime(entry.creditHours)}'
        : '';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Удалить запись?'),
        content: Text(
          'Удалить запись от ${DateFormat('dd.MM.yyyy').format(entry.date)} '
          '($hoursLabel$creditLabel)?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Отмена'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              'Удалить',
              style: TextStyle(color: Theme.of(ctx).colorScheme.error),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await context.read<HoursProvider>().deleteHourEntry(entry.id);
    if (!mounted) return;
    Navigator.pop(context);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Запись удалена')));
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final page = Scaffold(
      appBar: CustomAppBar(
        title: _isEditMode ? 'Правка записи' : 'Добавить часы',
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Назад',
          onPressed: () => Navigator.maybePop(context),
        ),
        actions: [
          if (_isEditMode)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: 'Удалить запись',
              onPressed: _confirmDelete,
            ),
          IconButton(
            icon: const Icon(Icons.check),
            tooltip: 'Сохранить',
            onPressed: _save,
          ),
        ],
      ),
      body: ContentWidth(child: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Date picker
            Semantics(
              button: true,
              child: InkWell(
                onTap: () => _selectDate(context),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    border: Border.all(color: colorScheme.outlineVariant),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.calendar_today),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            DateFormat('dd.MM.yyyy').format(_selectedDate),
                            style: Theme.of(context).textTheme.bodyLarge,
                          ),
                        ),
                      ),
                      Icon(
                        Icons.arrow_drop_down,
                        color: colorScheme.mutedText,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Hours input — optional when DHD is provided
            TextFormField(
              controller: _hoursController,
              decoration: InputDecoration(
                labelText: 'Количество часов',
                hintText: 'Необязательно, если есть ДХД',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                prefixIcon: const Icon(Icons.access_time),
                helperText: 'Часы:минуты (1:15) или 1.25',
                helperMaxLines: 2,
              ),
              keyboardType: TextInputType.datetime,
              textInputAction: TextInputAction.next,
              validator: (value) {
                if (value == null || value.trim().isEmpty) return null;
                final hours = TimeFormatter.parseHoursInput(value);
                if (hours == null || hours < 0) {
                  return 'Например: 1:15 или 1.25';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),

            // Credit hours (ДХД) input — optional, no upper limit
            TextFormField(
              controller: _creditHoursController,
              decoration: InputDecoration(
                labelText: 'Кредит часов (ДХД)',
                hintText: 'Необязательно',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                prefixIcon: const Icon(Icons.school_outlined),
                helperText: 'Часы:минуты (1:30) или 1.5',
                helperMaxLines: 2,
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
          ],
        ),
      )),
    );
    return UnsavedChangesGuard(
      listenables: [_hoursController, _creditHoursController],
      isDirty: _isDirty,
      // Время таймера при выходе не теряется: он продолжает идти.
      message: widget.stopTimerOnSave
          ? 'Изменения пропадут. Таймер продолжит идти.'
          : 'Введённые данные пропадут.',
      child: page,
    );
  }
}
