import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/territory.dart';
import '../../models/territory_house.dart';
import '../../providers/territories_provider.dart';
import '../../providers/territory_houses_provider.dart';
import '../../providers/territory_records_provider.dart';
import '../../services/storage_service.dart';
import '../../widgets/ios_glass.dart';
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

    return Scaffold(
      appBar: const CustomAppBar(title: 'Участки'),
      body: ContentWidth(
        child: provider.isLoading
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
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: AppSearchField(
                      controller: _search,
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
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
                            itemBuilder: (context, index) {
                              final territory = list[index];
                              return _row(
                                territory,
                                houses[territory.id]?.length ?? 0,
                                lastDates[territory.id],
                              );
                            },
                          ),
                  ),
                ],
              ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _push(const AddTerritoryScreen()),
        tooltip: 'Добавить участок',
        icon: const Icon(Icons.add),
        label: const Text('Участок'),
      ),
    );
  }

  Widget _row(Territory territory, int houseCount, DateTime? lastDate) {
    final index = territory.postalCode?.trim() ?? '';
    return ListTile(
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
        itemBuilder: (_) => [
          PopupMenuItem(
            value: () => exportTerritory(context, territory),
            child: const Text('Экспорт'),
          ),
          PopupMenuItem(
            value: () => _push(EditTerritoryScreen(territory: territory)),
            child: const Text('Править'),
          ),
          PopupMenuItem(
            value: () => deleteTerritoryWithConfirm(context, territory),
            child: const Text('Удалить'),
          ),
        ],
      ),
    );
  }
}
