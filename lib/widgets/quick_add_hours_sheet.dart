import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/hour_entry.dart';
import '../providers/hours_provider.dart';
import '../utils/status_colors.dart';
import '../utils/time_formatter.dart';
import 'app_sheet.dart';
import 'date_chips.dart';
import 'hours_minutes_input.dart';
import 'long_day_dialog.dart';
import 'undo_snack_bar.dart';

/// Удаляет запись и предлагает «Отменить»; false — удалить не вышло.
Future<bool> deleteHourEntryWithUndo(
  ScaffoldMessengerState messenger,
  HoursProvider provider,
  HourEntry entry,
) async {
  try {
    await provider.deleteHourEntry(entry.id);
  } catch (e) {
    debugPrint('Error deleting hour entry: $e');
    return false;
  }
  showUndoSnackBar(
    messenger,
    'Запись удалена',
    () => provider.addHourEntry(entry),
  );
  return true;
}

/// Единственная форма часов: добавление, правка, остановка таймера и виджет.
class QuickAddHoursSheet extends StatefulWidget {
  /// Задана — форма правит эту запись.
  final HourEntry? entry;

  /// День новой записи; по умолчанию сегодня.
  final DateTime? initialDate;
  final double? initialHours;

  /// Таймер останавливается только после успешной записи.
  final bool stopTimerOnSave;

  const QuickAddHoursSheet({
    super.key,
    this.entry,
    this.initialDate,
    this.initialHours,
    this.stopTimerOnSave = false,
  });

  /// Возвращает день сохранённой записи; null — ничего не сохранили.
  static Future<DateTime?> show(
    BuildContext context, {
    HourEntry? entry,
    DateTime? initialDate,
    double? initialHours,
    bool stopTimerOnSave = false,
  }) {
    return showAppSheet<DateTime>(
      context,
      builder: (_) => QuickAddHoursSheet(
        entry: entry,
        initialDate: initialDate,
        initialHours: initialHours,
        stopTimerOnSave: stopTimerOnSave,
      ),
    );
  }

  @override
  State<QuickAddHoursSheet> createState() => _QuickAddHoursSheetState();
}

class _QuickAddHoursSheetState extends State<QuickAddHoursSheet> {
  late final TextEditingController _noteController;
  late final DateTime _openedDate;
  late final int _openedMinutes;
  late final int _openedCredit;
  late DateTime _date;
  int? _minutes;
  int? _credit;
  late bool _showCredit;
  bool _isSaving = false;
  String? _errorText;
  // Запуск таймера, из которого открыли форму: пока она открыта, часы могут
  // его записать или запустить другой.
  int? _timerStart;

  static int _toMinutes(double hours) => (hours * 60).round();

  @override
  void initState() {
    super.initState();
    final entry = widget.entry;
    if (entry != null) {
      _date = entry.date;
    } else {
      // Будущий день записать нельзя.
      final now = DateTime.now();
      final date = widget.initialDate ?? now;
      _date = date.isAfter(now) || date.year < 2020 ? now : date;
    }
    if (widget.stopTimerOnSave) {
      _timerStart = context
          .read<HoursProvider>()
          .timerStartTime
          ?.millisecondsSinceEpoch;
    }
    _openedDate = _date;
    _openedMinutes = _toMinutes(entry?.hours ?? widget.initialHours ?? 0);
    _openedCredit = _toMinutes(entry?.creditHours ?? 0);
    _minutes = _openedMinutes;
    _credit = _openedCredit;
    _showCredit = _openedCredit > 0;
    _noteController = TextEditingController(text: entry?.notes ?? '');
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  bool _isDirty() =>
      !DateUtils.isSameDay(_date, _openedDate) ||
      _minutes != _openedMinutes ||
      _credit != _openedCredit ||
      _noteController.text != (widget.entry?.notes ?? '');

  Future<void> _save() async {
    final minutes = _minutes;
    final credit = _credit;
    if (minutes == null || credit == null) {
      setState(() => _errorText = 'Минут не больше 59');
      return;
    }
    final entry = widget.entry;
    // Нетронутое время не пересчитываем: в старых записях есть секунды и доли.
    final hours = entry != null && minutes == _openedMinutes
        ? entry.hours
        : minutes / 60;
    final creditHours = entry != null && credit == _openedCredit
        ? entry.creditHours
        : credit / 60;
    if (hours <= 0 && creditHours <= 0) {
      setState(() => _errorText = 'Укажите часы служения или ДХД');
      return;
    }

    setState(() {
      _isSaving = true;
      _errorText = null;
    });
    try {
      if (!await confirmLongDay(context, hours, creditHours) || !mounted) {
        return;
      }
      final note = _noteController.text;
      final notes = entry != null && note == (entry.notes ?? '')
          ? entry.notes
          : note.trim().isEmpty
          ? null
          : note.trim();
      final provider = context.read<HoursProvider>();
      if (entry != null) {
        entry
          ..date = _date
          ..hours = hours
          ..creditHours = creditHours
          ..notes = notes;
        await provider.updateHourEntry(entry);
      } else {
        final timer = _timerStart;
        if (timer != null && provider.isTimerSaved(timer)) {
          setState(() => _errorText = 'Этот таймер уже записан на часах');
          return;
        }
        await provider.addHourEntry(
          HourEntry(
            date: _date,
            hours: hours,
            creditHours: creditHours,
            notes: notes,
          ),
        );
        if (timer != null) provider.finishTimer(timer);
      }
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context)..clearSnackBars();
      Navigator.pop(context, _date);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            entry != null
                ? 'Запись обновлена'
                : 'Записано ${TimeFormatter.formatHoursToTime(hours + creditHours)} '
                      'за ${DateFormat('d MMMM', 'ru').format(_date)}',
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

  Future<void> _delete() async {
    final deleted = await deleteHourEntryWithUndo(
      ScaffoldMessenger.of(context),
      context.read<HoursProvider>(),
      widget.entry!,
    );
    if (!mounted) return;
    if (deleted) {
      Navigator.pop(context);
    } else {
      setState(() => _errorText = 'Не удалось удалить запись.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return AppSheet(
      title: widget.entry != null ? 'Правка записи' : 'Часы',
      isDirty: _isDirty,
      listenables: [_noteController],
      footer: FilledButton(
        onPressed: _isSaving ? null : _save,
        child: const Text('Сохранить'),
      ),
      children: [
        if (widget.stopTimerOnSave) ...[
          Text(
            'Таймер идёт, пока вы не сохраните',
            style: TextStyle(color: colors.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
        ],
        DateChips(value: _date, onChanged: (d) => setState(() => _date = d)),
        const SizedBox(height: 16),
        Text('Служение', style: theme.textTheme.titleSmall),
        const SizedBox(height: 16),
        HoursMinutesInput(
          value: _minutes,
          onChanged: (v) => setState(() => _minutes = v),
        ),
        Wrap(
          spacing: 8,
          children: [
            for (final preset in const [60, 90, 120, 180])
              ChoiceChip(
                label: Text(TimeFormatter.formatHoursToTime(preset / 60)),
                selected: _minutes == preset,
                onSelected: (_) => setState(() => _minutes = preset),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (_showCredit) ...[
          Text(
            'ДХД',
            style: theme.textTheme.titleSmall?.copyWith(
              color: colors.successText,
            ),
          ),
          const SizedBox(height: 16),
          HoursMinutesInput(
            value: _credit,
            onChanged: (v) => setState(() => _credit = v),
          ),
        ] else
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => setState(() => _showCredit = true),
              icon: const Icon(Icons.add),
              label: const Text('Добавить ДХД'),
            ),
          ),
        const SizedBox(height: 16),
        TextField(
          controller: _noteController,
          minLines: 2,
          maxLines: 4,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'Заметка'),
        ),
        if (_errorText != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Semantics(
              liveRegion: true,
              child: Text(_errorText!, style: TextStyle(color: colors.error)),
            ),
          ),
        if (widget.entry != null)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _isSaving ? null : _delete,
              style: TextButton.styleFrom(foregroundColor: colors.error),
              icon: const Icon(Icons.delete_outline),
              label: const Text('Удалить запись'),
            ),
          ),
      ],
    );
  }
}
