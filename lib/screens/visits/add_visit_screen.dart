import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/visit.dart';
import '../../providers/visits_provider.dart';
import '../../services/storage_service.dart';
import '../../widgets/app_sheet.dart';
import '../../widgets/content_width.dart';
import '../../widgets/custom_app_bar.dart';
import '../../widgets/date_chips.dart';
import '../../widgets/status_label.dart';
import '../../widgets/unsaved_changes_guard.dart';
import 'visit_common.dart';

/// Форма посещения: новое или правка [visit]. Новое возвращается из маршрута.
class AddVisitScreen extends StatefulWidget {
  final Visit? visit;
  final String? initialPersonName;
  final String? linkedHouseId;
  final String? linkedTerritoryId;
  final String? linkedTerritoryFieldNumber;
  final String? linkedHouseLabel;
  final VisitSource? source;

  const AddVisitScreen({
    super.key,
    this.visit,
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
  late final _name = TextEditingController(
    text: widget.visit?.personName ?? widget.initialPersonName ?? '',
  );
  late final _notes = TextEditingController(text: widget.visit?.notes ?? '');
  late final _phone = TextEditingController(text: widget.visit?.phone ?? '');
  late final DateTime _initialDate = widget.visit?.date ?? DateTime.now();
  late DateTime _date = _initialDate;
  late final VisitStatus _initialKind = widget.visit == null
      ? VisitStatus.repeat
      : visitStatus(widget.visit!);
  late VisitStatus _kind = _initialKind;
  late final DateTime? _initialMeeting = widget.visit?.nextMeeting;
  late DateTime? _meeting = _initialMeeting;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _notes.dispose();
    _phone.dispose();
    super.dispose();
  }

  bool _isDirty() =>
      _name.text !=
          (widget.visit?.personName ?? widget.initialPersonName ?? '') ||
      _notes.text != (widget.visit?.notes ?? '') ||
      _phone.text != (widget.visit?.phone ?? '') ||
      _date != _initialDate ||
      _kind != _initialKind ||
      _meeting != _initialMeeting;

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    final old = widget.visit;
    final linkedHouseId = widget.linkedHouseId;
    final messenger = ScaffoldMessenger.of(context);
    if (linkedHouseId != null &&
        context
            .read<StorageService>()
            .getVisitsForHouse(linkedHouseId)
            .isNotEmpty) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Для этого дома уже есть посещение')),
      );
      return;
    }
    _saving = true;
    // Пока тип не трогали, старые флаги остаются как были (бывают оба сразу).
    final keepKind = old != null && _kind == _initialKind;
    final phone = _phone.text.trim();
    final visit = Visit(
      id: old?.id,
      date: _date,
      personName: _name.text,
      notes: _notes.text.isEmpty ? null : _notes.text,
      isReturnVisit: keepKind ? old.isReturnVisit : _kind == VisitStatus.repeat,
      isStudy: keepKind ? old.isStudy : _kind == VisitStatus.study,
      phone: phone.isEmpty ? null : phone,
      nextMeeting: _meeting,
      houseId: old != null ? old.houseId : linkedHouseId,
      territoryId: old != null ? old.territoryId : widget.linkedTerritoryId,
      territoryFieldNumberSnapshot: old != null
          ? old.territoryFieldNumberSnapshot
          : widget.linkedTerritoryFieldNumber,
      houseLabelSnapshot: old != null
          ? old.houseLabelSnapshot
          : widget.linkedHouseLabel,
      visitSource: old != null
          ? old.visitSource
          : widget.source ??
                (linkedHouseId != null
                    ? VisitSource.house
                    : VisitSource.manual),
    );
    final visits = context.read<VisitsProvider>();
    final navigator = Navigator.of(context);
    await (old == null ? visits.addVisit(visit) : visits.updateVisit(visit));
    if (!mounted) return;
    navigator.pop(visit);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          old == null ? 'Посещение добавлено' : 'Посещение обновлено',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final meeting = _meeting;
    return UnsavedChangesGuard(
      listenables: [_name, _notes, _phone],
      isDirty: _isDirty,
      child: Scaffold(
        appBar: CustomAppBar(
          title: widget.visit == null ? 'Новый человек' : 'Правка посещения',
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            tooltip: 'Назад',
            onPressed: () => Navigator.maybePop(context),
          ),
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              8,
              16,
              16 + MediaQuery.viewInsetsOf(context).bottom,
            ),
            // Та же ширина, что у ContentWidth, но без растяжения по высоте.
            child: Align(
              heightFactor: 1,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 700),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: largeButtonStyle,
                    onPressed: _save,
                    child: const Text('Сохранить'),
                  ),
                ),
              ),
            ),
          ),
        ),
        body: ContentWidth(
          child: Form(
            key: _formKey,
            // Не ListView: поле вне экрана не должно выпадать из проверки.
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextFormField(
                    controller: _name,
                    decoration: const InputDecoration(
                      labelText: 'Имя человека',
                    ),
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Введите имя'
                        : null,
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final kind in const [
                        VisitStatus.firstTalk,
                        VisitStatus.repeat,
                        VisitStatus.study,
                      ])
                        ChoiceChip(
                          label: Text(kind.label),
                          selected: _kind == kind,
                          onSelected: (_) => setState(() => _kind = kind),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Text('Дата знакомства'),
                  DateChips(
                    value: _date,
                    onChanged: (d) => setState(() => _date = d),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _notes,
                    decoration: const InputDecoration(labelText: 'Примечание'),
                    textCapitalization: TextCapitalization.sentences,
                    keyboardType: TextInputType.multiline,
                    minLines: 3,
                    maxLines: 8,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _phone,
                    decoration: const InputDecoration(labelText: 'Телефон'),
                    keyboardType: TextInputType.phone,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    meeting == null
                        ? 'Следующая встреча'
                        : 'Следующая встреча: ${dayLabel(meeting)}',
                  ),
                  MeetingChips(
                    value: meeting,
                    onChanged: (d) => setState(() => _meeting = d),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
