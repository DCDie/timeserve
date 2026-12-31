import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/territory.dart';
import '../../models/territory_house.dart';
import '../../providers/territories_provider.dart';
import '../../providers/territory_houses_provider.dart';
import '../../providers/territory_records_provider.dart';
import '../../services/storage_service.dart';
import '../../widgets/ios_controls.dart';
import '../../widgets/ios_glass.dart';
import '../../widgets/row_group.dart';
import '../../widgets/content_width.dart';
import '../../widgets/custom_app_bar.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/search_field.dart';
import 'add_territory_screen.dart';
import 'edit_territory_screen.dart';
import 'territory_common.dart';
import 'territory_detail_screen.dart';
import 'territory_export.dart';

class TerritoriesScreen extends StatefulWidget {
  const TerritoriesScreen({super.key});

  @override
  State<TerritoriesScreen> createState() => _TerritoriesScreenState();
}

class _TerritoriesScreenState extends State<TerritoriesScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _push(Widget screen) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TerritoriesProvider>();
    // Дома и записи меняются на других экранах.
    context.watch<TerritoryHousesProvider>();
    context.watch<TerritoryRecordsProvider>();
    final storage = context.read<StorageService>();

    // По одному проходу на всё построение, а не на каждую строку.
    final lastDates = <String, DateTime>{};
    for (final record in storage.getAllTerritoryRecords()) {
      final last = lastDates[record.territoryId];
      if (last == null || record.date.isAfter(last)) {
        lastDates[record.territoryId] = record.date;
      }
    }
    final houses = <String, List<TerritoryHouse>>{};
    for (final house in storage.getAllTerritoryHouses()) {
      if (house.parentHouseId != null) continue;
      houses.putIfAbsent(house.territoryId, () => []).add(house);
    }

    final query = _search.text.trim().toLowerCase();
    final list = [
      for (final t in provider.territories)
        if (query.isEmpty ||
            [
              'участок ${t.fieldNumber}',
              t.postalCode ?? '',
              for (final h in houses[t.id] ?? const <TerritoryHouse>[])
                houseTitle(h),
            ].join(' | ').toLowerCase().contains(query))
          t,
    ];

    final add = PrimaryAction(
      icon: Icons.add,
      label: 'Участок',
      tooltip: 'Добавить участок',
      onPressed: () => _push(const AddTerritoryScreen()),
    );
    final search = Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: AppSearchField(
        controller: _search,
        onChanged: (_) => setState(() {}),
      ),
    );
    Widget row(int index) {
      final territory = list[index];
      return _row(
        territory,
        houses[territory.id]?.length ?? 0,
        lastDates[territory.id],
      );
    }

    return Scaffold(
      appBar: CustomAppBar(
        title: 'Участки',
        largeTitle: true,
        primaryAction: add,
      ),
      extendBodyBehindAppBar: isIos,
      body: ContentWidth(
        child: isIos
            ? _iosBody(provider, search, list.length, row)
            : provider.isLoading
            ? const Center(child: LoadingIndicator())
            : provider.territories.isEmpty
            ? EmptyState(
                icon: Icons.map_outlined,
                message: 'Нет участков',
                actionLabel: 'Добавить участок',
                onAction: () => _push(const AddTerritoryScreen()),
              )
            : Column(
                children: [
                  search,
                  Expanded(
                    child: list.isEmpty
                        ? const Center(child: Text('Ничего не нашли'))
                        : ListView.separated(
                            // Место под кнопкой «Участок».
                            padding: EdgeInsets.only(
                              bottom: 96 + tabBarInset(context),
                            ),
                            itemCount: list.length,
                            separatorBuilder: (_, _) =>
                                const Divider(height: 1, indent: 16),
                            itemBuilder: (context, index) => row(index),
                          ),
                  ),
                ],
              ),
      ),
      floatingActionButton: add.fab,
    );
  }

  Widget _iosBody(
    TerritoriesProvider provider,
    Widget search,
    int count,
    Widget Function(int) row,
  ) {
    return CustomScrollView(
      slivers: [
        const SliverToBoxAdapter(child: LargeTitle('Участки')),
        if (provider.isLoading)
          const SliverFillRemaining(child: Center(child: LoadingIndicator()))
        else if (provider.territories.isEmpty)
          SliverFillRemaining(
            child: EmptyState(
              icon: Icons.map_outlined,
              message: 'Нет участков',
              actionLabel: 'Добавить участок',
              onAction: () => _push(const AddTerritoryScreen()),
            ),
          )
        else ...[
          SliverToBoxAdapter(child: search),
          if (count == 0)
            const SliverFillRemaining(
              child: Center(child: Text('Ничего не нашли')),
            )
          else
            SliverList.builder(
              itemCount: count,
              itemBuilder: (_, i) => RowCard(
                isFirst: i == 0,
                isLast: i == count - 1,
                child: row(i),
              ),
            ),
          SliverToBoxAdapter(
            child: SizedBox(height: 16 + tabBarInset(context)),
          ),
        ],
      ],
    );
  }

  Widget _row(Territory territory, int houseCount, DateTime? lastDate) {
    final index = territory.postalCode?.trim() ?? '';
    final tile = ListTile(
      contentPadding: const EdgeInsets.only(left: 16, right: 4),
      leading: const Icon(Icons.map_outlined),
      title: Text('Участок ${territory.fieldNumber}'),
      subtitle: Text(
        '${index.isEmpty ? '' : 'Индекс $index · '}'
        '${houseCount == 0 ? 'домов пока нет' : countRu(houseCount, 'дом', 'дома', 'домов')}\n'
        '${lastDate == null ? 'Записей пока нет' : 'Последняя запись ${dayText(lastDate)}'}',
      ),
      onTap: () => _push(TerritoryDetailScreen(territory: territory)),
      trailing: PopupMenuButton<VoidCallback>(
        tooltip: 'Меню: участок ${territory.fieldNumber}',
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
            value: () => _push(EditTerritoryScreen(territory: territory)),
            icon: Icons.edit_outlined,
            label: 'Править',
          ),
          appMenuItem(
            menu,
            value: () => deleteTerritoryWithConfirm(context, territory),
            icon: Icons.delete_outline,
            label: 'Удалить',
            destructive: true,
          ),
        ],
      ),
    );
    return SwipeToDelete(
      key: ValueKey(territory.id),
      onDelete: () => deleteTerritoryWithConfirm(context, territory),
      child: tile,
    );
  }
}
