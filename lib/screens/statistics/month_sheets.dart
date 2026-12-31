import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../providers/visits_provider.dart';
import '../../widgets/app_sheet.dart';

Future<void> showStudiesSheet(BuildContext context, DateTime month) =>
    showAppSheet(context, builder: (_) => _StudiesSheet(month));

Future<void> showNoteSheet(BuildContext context, DateTime month) =>
    showAppSheet(context, builder: (_) => _NoteSheet(month));

String _title(String what, DateTime month) =>
    '$what, ${DateFormat('LLLL yyyy', 'ru').format(month)}';

class _StudiesSheet extends StatefulWidget {
  final DateTime month;

  const _StudiesSheet(this.month);

  @override
  State<_StudiesSheet> createState() => _StudiesSheetState();
}

class _StudiesSheetState extends State<_StudiesSheet> {
  late final String _initial = context
      .read<VisitsProvider>()
      .getEffectiveStudiesForMonth(widget.month.year, widget.month.month)
      .toString();
  late final _controller = TextEditingController(text: _initial);
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final text = _controller.text.trim();
    final value = int.tryParse(text);
    if (value == null || value < 0 || text.length > 3) {
      setState(() => _error = 'Введите целое число 0 или больше');
      return;
    }
    // Без изменения месяц не переводится на ручной счёт.
    if (_controller.text != _initial) {
      await context.read<VisitsProvider>().setManualStudies(
        widget.month,
        value,
      );
    }
    if (mounted) Navigator.pop(context);
  }

  Future<void> _automatic() async {
    await context.read<VisitsProvider>().clearManualStudies(widget.month);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final manual = context.read<VisitsProvider>().hasManualStudies(
      widget.month,
    );
    return AppSheet(
      title: _title('Изучения', widget.month),
      isDirty: () => _controller.text != _initial,
      listenables: [_controller],
      footer: FilledButton(onPressed: _save, child: const Text('Сохранить')),
      children: [
        TextField(
          controller: _controller,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: 'Изучений',
            errorText: _error,
            errorMaxLines: 3,
          ),
        ),
        if (manual)
          TextButton(
            onPressed: _automatic,
            child: const Text('Считать автоматически'),
          ),
      ],
    );
  }
}

class _NoteSheet extends StatefulWidget {
  final DateTime month;

  const _NoteSheet(this.month);

  @override
  State<_NoteSheet> createState() => _NoteSheetState();
}

class _NoteSheetState extends State<_NoteSheet> {
  late final String _initial = context
      .read<VisitsProvider>()
      .getManualNoteForMonth(widget.month.year, widget.month.month);
  late final _controller = TextEditingController(text: _initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    await context.read<VisitsProvider>().setManualNote(
      widget.month,
      _controller.text,
    );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return AppSheet(
      title: _title('Примечание', widget.month),
      isDirty: () => _controller.text != _initial,
      listenables: [_controller],
      footer: FilledButton(onPressed: _save, child: const Text('Сохранить')),
      children: [
        TextField(
          controller: _controller,
          minLines: 3,
          maxLines: 8,
          keyboardType: TextInputType.multiline,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'Примечание'),
        ),
      ],
    );
  }
}
