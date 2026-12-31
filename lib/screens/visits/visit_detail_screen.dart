import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/visit.dart';
import '../../providers/visit_records_provider.dart';
import '../../providers/visits_provider.dart';
import '../../services/storage_service.dart';
import '../../widgets/app_sheet.dart';
import '../../widgets/content_width.dart';
import '../../widgets/custom_app_bar.dart';
import '../../widgets/ios_controls.dart';
import '../../widgets/ios_glass.dart';
import '../../widgets/section_header.dart';
import '../../widgets/status_label.dart';
import '../territories/house_detail_screen.dart';
import '../territories/territory_detail_screen.dart';
import 'add_visit_screen.dart';
import 'talk_sheet.dart';
import 'visit_common.dart';
import '../../widgets/row_group.dart';

class VisitDetailScreen extends StatefulWidget {
  final Visit visit;

  const VisitDetailScreen({super.key, required this.visit});

  @override
  State<VisitDetailScreen> createState() => _VisitDetailScreenState();
}

class _VisitDetailScreenState extends State<VisitDetailScreen> {
  bool _pickingMeeting = false;

  /// Переход к дому или участку посещения; null, если их уже нет.
  Widget? _sourceScreen(StorageService storage, Visit visit) {
    for (final territory in storage.getAllTerritories()) {
      final houses = storage.getHousesForTerritory(territory.id);
      final house = houses.where((h) => h.id == visit.houseId).firstOrNull;
      if (house != null) {
        // Квартиру показываем в её доме.
        final parent = houses
            .where((h) => h.id == house.parentHouseId)
            .firstOrNull;
        return HouseDetailScreen(
          house: parent ?? house,
          territoryFieldNumber: territory.fieldNumber,
        );
      }
    }
    final territory = storage
        .getAllTerritories()
        .where((t) => t.id == visit.territoryId)
        .firstOrNull;
    return territory == null
        ? null
        : TerritoryDetailScreen(territory: territory);
  }

  Future<void> _call(String phone) async {
    final messenger = ScaffoldMessenger.of(context);
    var ok = false;
    try {
      ok = await launchUrl(
        Uri(scheme: 'tel', path: phone),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {}
    if (!ok) {
      messenger.showSnackBar(
        SnackBar(content: Text('Не удалось позвонить: $phone')),
      );
    }
  }

  void _editPhone(Visit visit) =>
      showAppSheet<void>(context, builder: (_) => _PhoneSheet(visit: visit));

  Future<void> _delete(Visit visit, int records) async {
    final navigator = Navigator.of(context);
    final deleted = await deleteVisitWithConfirm(context, visit, records);
    if (deleted && mounted) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    // Свежие данные берём из провайдера по id; widget.visit остаётся
    // запасным на время закрытия после удаления.
    final visit = context.watch<VisitsProvider>().visits.firstWhere(
      (v) => v.id == widget.visit.id,
      orElse: () => widget.visit,
    );
    // watch нужен для перестройки; список провайдера держит записи только
    // последнего открытого посещения, поэтому читаем из хранилища.
    context.watch<VisitRecordsProvider>();
    final storage = context.read<StorageService>();
    final records = storage.getVisitRecords(visit.id)
      ..sort((a, b) => b.date.compareTo(a.date));
    final source = storage.getVisitSourceLabel(visit);
    final theme = Theme.of(context);
    final muted = TextStyle(color: theme.colorScheme.onSurfaceVariant);
    final phone = visit.phone;
    final meeting = visit.nextMeeting;
    final notes = visit.notes;

    final inlineMeeting =
        isIos &&
        !_pickingMeeting &&
        MediaQuery.textScalerOf(context).scale(16) <= 20;
    final meetingButton = TextButton(
      onPressed: () => setState(() => _pickingMeeting = true),
      child: Text(meeting == null ? 'Назначить' : 'Изменить'),
    );

    return Scaffold(
      appBar: CustomAppBar(
        title: isIos ? visit.personName : 'Посещение',
        largeTitle: true,
        leading: AppBackButton(onPressed: () => Navigator.pop(context)),
        actions: [
          PopupMenuButton<bool>(
            tooltip: 'Меню',
            icon: isIos ? const Icon(Icons.more_horiz) : null,
            onSelected: (edit) {
              if (edit) {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => AddVisitScreen(visit: visit),
                  ),
                );
              } else {
                _delete(visit, records.length);
              }
            },
            itemBuilder: (menu) => [
              appMenuItem(
                menu,
                value: true,
                icon: Icons.edit_outlined,
                label: 'Править',
              ),
              appMenuItem(
                menu,
                value: false,
                icon: Icons.delete_outline,
                label: 'Удалить посещение',
                destructive: true,
              ),
            ],
          ),
        ],
      ),
      extendBodyBehindAppBar: isIos,
      body: ContentWidth(
        child: ListView(
          padding: EdgeInsets.only(
            bottom: isIos ? 16 + tabBarInset(context) : 24,
          ),
          children: [
            if (isIos) LargeTitle(visit.personName),
            Padding(
              padding: EdgeInsets.fromLTRB(16, isIos ? 0 : 8, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!isIos) ...[
                    Text(visit.personName, style: theme.textTheme.titleLarge),
                    const SizedBox(height: 4),
                  ],
                  StatusLabel(visitStatus(visit)),
                  const SizedBox(height: 4),
                  Text('Знакомы с ${dayLabel(visit.date)}', style: muted),
                  if (records.isNotEmpty)
                    Text(
                      'Последнее повторное: ${dayLabel(records.first.date)}',
                      style: muted,
                    ),
                ],
              ),
            ),
            if (source != null)
              Builder(
                builder: (context) {
                  final screen = _sourceScreen(storage, visit);
                  final tile = ListTile(
                    leading: const Icon(Icons.location_on_outlined),
                    title: Text(source),
                    trailing: screen == null
                        ? null
                        : Icon(
                            Icons.chevron_right,
                            color: isIos
                                ? theme.colorScheme.onSurfaceVariant
                                : null,
                          ),
                    onTap: screen == null
                        ? null
                        : () async {
                            await Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => screen),
                            );
                            // Там могли поменять номер дома или участка.
                            if (mounted) setState(() {});
                          },
                  );
                  return isIos
                      ? Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: RowCard(
                            isFirst: true,
                            isLast: true,
                            child: tile,
                          ),
                        )
                      : tile;
                },
              ),
            if (notes != null && notes.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Text(notes, style: muted),
              ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: FilledButton.icon(
                style: largeButtonStyle,
                onPressed: () => showTalkSheet(context, visit: visit),
                icon: const Icon(Icons.edit_note),
                label: const Text('Записать разговор'),
              ),
            ),
            RowGroup(
              children: [
                ListTile(
                  leading: const Icon(Icons.call_outlined),
                  title: const Text('Телефон'),
                  subtitle: phone == null || phone.isEmpty ? null : Text(phone),
                  trailing: phone == null || phone.isEmpty
                      ? TextButton(
                          onPressed: () => _editPhone(visit),
                          child: const Text('Добавить'),
                        )
                      : Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Позвонить: ${visit.personName}',
                              icon: const Icon(Icons.call),
                              onPressed: () => _call(phone),
                            ),
                            const SizedBox(width: 8),
                            IconButton(
                              tooltip: 'Изменить телефон',
                              icon: const Icon(Icons.edit),
                              onPressed: () => _editPhone(visit),
                            ),
                          ],
                        ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ListTile(
                      leading: const Icon(Icons.event),
                      title: const Text('Следующая встреча'),
                      subtitle: meeting == null
                          ? null
                          : Text(meetingLabel(meeting)),
                      trailing: inlineMeeting ? meetingButton : null,
                    ),
                    // Кнопка под строкой: рядом с заголовком она не влезает при 200%.
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: _pickingMeeting
                          ? _onCard(
                              theme,
                              MeetingChips(
                                value: meeting,
                                onChanged: (date) {
                                  setState(() => _pickingMeeting = false);
                                  visit.nextMeeting = date;
                                  context.read<VisitsProvider>().updateVisit(
                                    visit,
                                  );
                                },
                              ),
                            )
                          : inlineMeeting
                          ? null
                          : Align(
                              alignment: Alignment.centerRight,
                              child: meetingButton,
                            ),
                    ),
                  ],
                ),
              ],
            ),
            const SectionHeader('История разговоров'),
            if (records.isEmpty)
              isIos
                  ? RowGroup(
                      children: [
                        ListTile(title: Text('Нет записей', style: muted)),
                      ],
                    )
                  : Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text('Нет записей', style: muted),
                    ),
            RowGroup(
              children: [
                for (final record in records)
                  SwipeToDelete(
                    key: ValueKey(record.id),
                    onDelete: () => deleteRecordWithUndo(
                      context.read<VisitRecordsProvider>(),
                      ScaffoldMessenger.of(context),
                      record,
                    ),
                    child: ListTile(
                      title: Text(dayLabel(record.date), style: muted),
                      subtitle: record.notes == null || record.notes!.isEmpty
                          ? null
                          : Text(
                              record.notes!,
                              style: theme.textTheme.bodyLarge,
                            ),
                      trailing: const Icon(Icons.edit_outlined),
                      onTap: () => showTalkRecordSheet(
                        context,
                        visit: visit,
                        record: record,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Чипы на белой карточке iOS: невыбранные серые, как в листах.
  Widget _onCard(ThemeData theme, Widget chips) {
    if (!isIos) return chips;
    final color = theme.chipTheme.color;
    return ChipTheme(
      data: theme.chipTheme.copyWith(
        color: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? color?.resolve(states)
              : iosGrey(theme.brightness),
        ),
      ),
      child: chips,
    );
  }
}

class _PhoneSheet extends StatefulWidget {
  final Visit visit;

  const _PhoneSheet({required this.visit});

  @override
  State<_PhoneSheet> createState() => _PhoneSheetState();
}

class _PhoneSheetState extends State<_PhoneSheet> {
  late final _phone = TextEditingController(text: widget.visit.phone ?? '');

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final visits = context.read<VisitsProvider>();
    final navigator = Navigator.of(context);
    final phone = _phone.text.trim();
    widget.visit.phone = phone.isEmpty ? null : phone;
    await visits.updateVisit(widget.visit);
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    return AppSheet(
      title: 'Телефон',
      listenables: [_phone],
      isDirty: () => _phone.text != (widget.visit.phone ?? ''),
      footer: FilledButton(onPressed: _save, child: const Text('Сохранить')),
      children: [
        TextField(
          controller: _phone,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Номер'),
          keyboardType: TextInputType.phone,
        ),
      ],
    );
  }
}
