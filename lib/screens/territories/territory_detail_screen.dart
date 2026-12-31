import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/territory.dart';
import '../../models/territory_house.dart';
import '../../models/visit.dart';
import '../../providers/territories_provider.dart';
import '../../providers/territory_houses_provider.dart';
import '../../providers/territory_records_provider.dart';
import '../../providers/visits_provider.dart';
import '../../services/storage_service.dart';
import '../../utils/photo_storage.dart';
import '../../widgets/content_width.dart';
import '../../widgets/ios_controls.dart';
import '../../widgets/ios_glass.dart';
import '../../widgets/custom_app_bar.dart';
import '../../widgets/status_label.dart';
import '../visits/add_visit_screen.dart';
import 'edit_territory_house_screen.dart';
import 'edit_territory_screen.dart';
import 'house_detail_screen.dart';
import 'photo_viewer_screen.dart';
import 'territory_common.dart';
import 'territory_export.dart';
import 'territory_record_sheet.dart';
import '../../widgets/row_group.dart';

enum _HouseFilter {
  all('Все'),
  none('Без отметки'),
  refusal('Ярый отказ'),
  visit('С посещением');

  const _HouseFilter(this.label);
  final String label;

  /// [statuses] — отметки самого дома и всех его квартир.
  bool matches(List<VisitStatus?> statuses) => switch (this) {
    all => true,
    none => statuses.every((s) => s == null),
    refusal => statuses.contains(VisitStatus.refusal),
    visit => statuses.any(
      (s) =>
          s == VisitStatus.study ||
          s == VisitStatus.repeat ||
          s == VisitStatus.firstTalk,
    ),
  };
}

class TerritoryDetailScreen extends StatefulWidget {
  final Territory territory;

  const TerritoryDetailScreen({super.key, required this.territory});

  @override
  State<TerritoryDetailScreen> createState() => _TerritoryDetailScreenState();
}

class _TerritoryDetailScreenState extends State<TerritoryDetailScreen>
    with SingleTickerProviderStateMixin {
  late final _tabs = TabController(length: 3, vsync: this);
  _HouseFilter _filter = _HouseFilter.all;

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _push(Widget screen) =>
      Navigator.push(context, MaterialPageRoute<void>(builder: (_) => screen));

  Future<void> _delete(Territory territory) async {
    final navigator = Navigator.of(context);
    if (await deleteTerritoryWithConfirm(context, territory)) navigator.pop();
  }

  Future<void> _edit(Territory territory) async {
    final navigator = Navigator.of(context);
    final deleted = await navigator.push<bool>(
      MaterialPageRoute(
        builder: (_) => EditTerritoryScreen(territory: territory),
      ),
    );
    if (deleted == true) navigator.pop();
  }

  Future<void> _addPhoto(Territory territory) async {
    final provider = context.read<TerritoriesProvider>();
    final stored = await pickPhoto(context, 'territory');
    if (stored == null) return;
    territory.photoPaths = [...territory.photoPaths, stored];
    await provider.updateTerritory(territory);
  }

  Future<void> _deleteHouse(TerritoryHouse house) async {
    if (!await confirmDeleteHouse(context, house) || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    await context.read<TerritoryHousesProvider>().deleteTerritoryHouse(
      house.id,
      house.territoryId,
    );
    messenger.showSnackBar(SnackBar(content: Text(houseDeletedMessage(house))));
  }

  @override
  Widget build(BuildContext context) {
    final territory = context
        .watch<TerritoriesProvider>()
        .territories
        .firstWhere(
          (t) => t.id == widget.territory.id,
          orElse: () => widget.territory,
        );
    // Провайдеры нужны только для обновления: их списки общие на все участки,
    // поэтому данные берутся из хранилища по id.
    context.watch<TerritoryHousesProvider>();
    context.watch<TerritoryRecordsProvider>();
    context.watch<VisitsProvider>();
    final storage = context.read<StorageService>();

    final records = storage.getTerritoryRecords(territory.id)
      ..sort((a, b) => b.date.compareTo(a.date));
    final houses = <TerritoryHouse>[];
    final apartments = <String, List<TerritoryHouse>>{};
    for (final h in storage.getHousesForTerritory(territory.id)) {
      final parent = h.parentHouseId;
      parent == null
          ? houses.add(h)
          : apartments.putIfAbsent(parent, () => []).add(h);
    }
    houses.sort((a, b) => compareHouseLabels(a.label, b.label));
    final visits = visitsByHouse(storage.getAllVisits());
    VisitStatus? statusOf(TerritoryHouse h) =>
        unitStatus(h, visits[h.id] ?? const []);
    final shown = [
      for (final h in houses)
        if (_filter.matches([statusOf(h), ...?apartments[h.id]?.map(statusOf)]))
          h,
    ];

    final index = territory.postalCode?.trim() ?? '';
    final notes = territory.notes ?? '';
    final muted = TextStyle(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    final tab = _tabs.index;

    final title = 'Участок ${territory.fieldNumber}';
    final addHouse = PrimaryAction(
      icon: Icons.add,
      label: 'Дом',
      tooltip: 'Добавить дом',
      onPressed: () => _push(
        EditTerritoryHouseScreen(
          territoryId: territory.id,
          territoryFieldNumber: territory.fieldNumber,
        ),
      ),
    );
    Widget houseRow(int i) => _houseRow(
      territory,
      shown[i],
      apartments[shown[i].id]?.length ?? 0,
      statusOf(shown[i]),
      visits[shown[i].id] ?? const [],
    );
    final chips = [
      for (final filter in _HouseFilter.values)
        ChoiceChip(
          label: Text(filter.label),
          selected: _filter == filter,
          onSelected: (_) => setState(() => _filter = filter),
        ),
    ];

    return Scaffold(
      appBar: CustomAppBar(
        title: title,
        largeTitle: true,
        primaryAction: tab == 0 ? addHouse : null,
        actions: [
          PopupMenuButton<VoidCallback>(
            tooltip: 'Меню участка',
            onSelected: (action) => action(),
            itemBuilder: (menu) => [
              appMenuItem(
                menu,
                value: () => exportTerritory(context, territory),
                icon: Icons.ios_share,
                label: 'Экспорт',
              ),
              appMenuItem(
                menu,
                value: () => _edit(territory),
                icon: Icons.edit_outlined,
                label: 'Править',
              ),
              appMenuItem(
                menu,
                value: () => _delete(territory),
                icon: Icons.delete_outline,
                label: 'Удалить участок',
                destructive: true,
              ),
            ],
          ),
        ],
      ),
      extendBodyBehindAppBar: isIos,
      body: ContentWidth(
        child: CustomScrollView(
          slivers: [
            if (isIos) SliverToBoxAdapter(child: LargeTitle(title)),
            SliverList.list(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        index.isEmpty ? 'Без индекса' : 'Индекс $index',
                        style: muted,
                      ),
                      Text(
                        records.isEmpty
                            ? 'Записей пока нет'
                            : 'Последняя запись ${dayText(records.first.date)}',
                        style: muted,
                      ),
                      if (notes.isNotEmpty) Text(notes),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                SegmentedTabs(
                  controller: _tabs,
                  // Крупный шрифт: три равные доли обрезали бы подписи.
                  isScrollable: MediaQuery.textScalerOf(context).scale(14) > 18,
                  onTap: (_) => setState(() {}),
                  labels: [
                    'Дома ${houses.length}',
                    'Записи ${records.length}',
                    'Фото ${territory.photoPaths.length}',
                  ],
                ),
              ],
            ),
            if (tab == 0) ...[
              SliverToBoxAdapter(
                child: Padding(
                  // iOS: поля внутри прокрутки, чипы уезжают за край экрана.
                  padding: isIos
                      ? const EdgeInsets.only(top: 8)
                      : const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: isIos
                      ? SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Row(spacing: 8, children: chips),
                        )
                      : Wrap(spacing: 8, children: chips),
                ),
              ),
              if (shown.isEmpty)
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.all(32),
                    child: Text('Нет домов', textAlign: TextAlign.center),
                  ),
                )
              else if (isIos)
                SliverList.builder(
                  itemCount: shown.length,
                  itemBuilder: (_, i) => RowCard(
                    isFirst: i == 0,
                    isLast: i == shown.length - 1,
                    child: SwipeToDelete(
                      key: ValueKey(shown[i].id),
                      onDelete: () => _deleteHouse(shown[i]),
                      child: houseRow(i),
                    ),
                  ),
                )
              else
                SliverList.separated(
                  itemCount: shown.length,
                  separatorBuilder: (_, _) =>
                      const Divider(height: 1, indent: 16),
                  itemBuilder: (context, i) => houseRow(i),
                ),
            ] else if (tab == 1)
              SliverList.list(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FilledButton.tonalIcon(
                        style: tonalStyle(context),
                        onPressed: () => showTerritoryRecordSheet(
                          context,
                          territoryId: territory.id,
                        ),
                        icon: const Icon(Icons.add),
                        label: const Text('Добавить запись'),
                      ),
                    ),
                  ),
                  if (records.isEmpty)
                    const ListTile(title: Text('Нет записей')),
                  RowGroup(
                    children: [
                      for (final record in records)
                        SwipeToDelete(
                          key: ValueKey(record.id),
                          onDelete: () => deleteRecordWithUndo(
                            context.read<TerritoryRecordsProvider>(),
                            ScaffoldMessenger.of(context),
                            record,
                          ),
                          child: ListTile(
                            title: Text(dayText(record.date)),
                            subtitle: (record.notes ?? '').isEmpty
                                ? null
                                : Text(record.notes!),
                            trailing: const Icon(Icons.edit_outlined),
                            onTap: () => showTerritoryRecordSheet(
                              context,
                              territoryId: territory.id,
                              record: record,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              )
            else
              SliverList.list(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Фото хранятся только на этом телефоне'),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (
                              var i = 0;
                              i < territory.photoPaths.length;
                              i++
                            )
                              PhotoThumbnail(
                                territory.photoPaths[i],
                                size: 120,
                                onTap: () => _push(
                                  PhotoViewerScreen(
                                    photoPaths: territory.photoPaths,
                                    initialIndex: i,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        FilledButton.tonalIcon(
                          style: tonalStyle(context),
                          onPressed: () => _addPhoto(territory),
                          icon: const Icon(Icons.add_a_photo_outlined),
                          label: const Text('Добавить фото'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            SliverPadding(
              padding: EdgeInsets.only(
                bottom: isIos ? 16 + tabBarInset(context) : 96,
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: tab == 0 ? addHouse.fab : null,
    );
  }

  Widget _houseRow(
    Territory territory,
    TerritoryHouse house,
    int apartmentCount,
    VisitStatus? status,
    List<Visit> visits,
  ) {
    final title = houseTitle(house);
    final kind = apartmentCount > 0
        ? countRu(apartmentCount, 'квартира', 'квартиры', 'квартир')
        : house.unitType == HouseUnitType.house
        ? 'частный дом'
        : 'квартира';
    return ListTile(
      contentPadding: const EdgeInsets.only(left: 16, right: 4),
      leading: Icon(
        apartmentCount > 0 || house.unitType == HouseUnitType.apartment
            ? Icons.apartment_outlined
            : Icons.home_outlined,
      ),
      title: Text(title),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$kind · ${house.language.displayName.toLowerCase()}'),
          if (status != null && status != VisitStatus.notHome)
            StatusLabel(status),
        ],
      ),
      onTap: () => _push(
        HouseDetailScreen(
          house: house,
          territoryFieldNumber: territory.fieldNumber,
        ),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (house.latitude != null && house.longitude != null)
            IconButton(
              tooltip: 'Маршрут: $title',
              icon: const Icon(Icons.directions_outlined),
              onPressed: () => openRoute(context, house, territory.fieldNumber),
            ),
          const SizedBox(width: 8),
          PopupMenuButton<VoidCallback>(
            tooltip: 'Меню: $title',
            onSelected: (action) => action(),
            itemBuilder: (menu) => [
              // AddVisitScreen не даёт второе посещение того же дома.
              if (visits.isEmpty)
                appMenuItem(
                  menu,
                  value: () => _push(
                    AddVisitScreen(
                      initialPersonName:
                          'Участок ${territory.fieldNumber} / ${house.label}',
                      linkedHouseId: house.id,
                      linkedTerritoryId: territory.id,
                      linkedTerritoryFieldNumber: territory.fieldNumber,
                      linkedHouseLabel: house.label,
                      source: VisitSource.house,
                    ),
                  ),
                  icon: Icons.person_add_alt_1,
                  label: 'Добавить посещение',
                ),
              appMenuItem(
                menu,
                value: () => _deleteHouse(house),
                icon: Icons.delete_outline,
                label: 'Удалить',
                destructive: true,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
