import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../models/territory.dart';
import '../../models/territory_house.dart';
import '../../models/visit.dart';
import '../../providers/territories_provider.dart';
import '../../providers/territory_houses_provider.dart';
import '../../providers/territory_records_provider.dart';
import '../../services/storage_service.dart';
import '../../utils/maps_launcher.dart';
import '../../widgets/custom_app_bar.dart';
import '../../utils/photo_storage.dart';
import '../../utils/status_colors.dart';
import '../../widgets/content_width.dart';
import '../visits/add_visit_screen.dart';
import '../visits/visit_detail_screen.dart';
import 'add_territory_record_screen.dart';
import 'edit_territory_house_screen.dart';
import 'edit_territory_record_screen.dart';
import 'edit_territory_screen.dart';
import 'house_detail_screen.dart';
import 'photo_viewer_screen.dart';

class TerritoryDetailScreen extends StatefulWidget {
  final Territory territory;

  const TerritoryDetailScreen({super.key, required this.territory});

  @override
  State<TerritoryDetailScreen> createState() => _TerritoryDetailScreenState();
}

class _TerritoryDetailScreenState extends State<TerritoryDetailScreen> {
  Territory? _currentTerritory;

  @override
  void initState() {
    super.initState();
    _currentTerritory = widget.territory;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadData();
    });
  }

  Future<void> _loadData() async {
    await context.read<TerritoryRecordsProvider>().loadRecordsForTerritory(
      widget.territory.id,
    );
    await context.read<TerritoryHousesProvider>().loadHousesForTerritory(
      widget.territory.id,
    );
  }

  void _refreshTerritory() {
    final territoriesProvider = context.read<TerritoriesProvider>();
    final updated = territoriesProvider.territories.firstWhere(
      (territory) => territory.id == widget.territory.id,
      orElse: () => widget.territory,
    );
    setState(() {
      _currentTerritory = updated;
    });
  }

  Future<void> _openHouseEditor({
    TerritoryHouse? house,
    bool openInViewMode = false,
  }) async {
    final territory = _currentTerritory ?? widget.territory;
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => EditTerritoryHouseScreen(
          territoryId: territory.id,
          territoryFieldNumber: territory.fieldNumber,
          house: house,
          openInViewMode: openInViewMode,
        ),
      ),
    );
    if (changed == true && mounted) {
      await context.read<TerritoryHousesProvider>().loadHousesForTerritory(
        territory.id,
      );
    }
  }

  Future<void> _openHouseDetail(TerritoryHouse house) async {
    final territory = _currentTerritory ?? widget.territory;
    await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => HouseDetailScreen(
          house: house,
          territoryFieldNumber: territory.fieldNumber,
        ),
      ),
    );
    if (!mounted) return;
    await context.read<TerritoryHousesProvider>().loadHousesForTerritory(
      territory.id,
    );
  }

  Future<void> _deleteHouse(TerritoryHouse house) async {
    final confirmed = await confirmDeleteHouse(context, house);
    if (!confirmed || !mounted) return;

    await context.read<TerritoryHousesProvider>().deleteTerritoryHouse(
      house.id,
      house.territoryId,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(houseDeletedMessage(house))));
  }

  Future<void> _addVisitFromHouse(
    Territory territory,
    TerritoryHouse house,
  ) async {
    final existingVisits = context.read<StorageService>().getVisitsForHouse(
      house.id,
    );
    if (existingVisits.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Для этого дома уже добавлено посещение')),
      );
      return;
    }

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => AddVisitScreen(
          initialPersonName:
              'Участок ${territory.fieldNumber} / ${house.label}',
          linkedHouseId: house.id,
          linkedTerritoryId: territory.id,
          linkedTerritoryFieldNumber: territory.fieldNumber,
          linkedHouseLabel: house.label,
          source: VisitSource.house,
        ),
      ),
    );
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _openVisitDetail(Visit visit) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => VisitDetailScreen(visit: visit)),
    );
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _openRouteToHouse(
    Territory territory,
    TerritoryHouse house,
  ) async {
    final lat = house.latitude;
    final lng = house.longitude;
    if (lat == null || lng == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Для этого дома не выбрана геометка')),
      );
      return;
    }

    final opened = await MapsLauncher.openRoute(
      latitude: lat,
      longitude: lng,
      label: 'Участок ${territory.fieldNumber} / ${house.label}',
    );

    if (!mounted) return;
    if (!opened) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Не удалось открыть карты для построения маршрута'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final territory = _currentTerritory ?? widget.territory;
    return Scaffold(
      appBar: CustomAppBar(
        title: 'Участок ${territory.fieldNumber}',
        leading: IconButton(
          tooltip: 'Назад',
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            tooltip: 'Править участок',
            icon: const Icon(Icons.edit),
            onPressed: () async {
              final deleted = await Navigator.push<bool>(
                context,
                MaterialPageRoute(
                  builder: (context) =>
                      EditTerritoryScreen(territory: territory),
                ),
              );
              if (!context.mounted) return;
              if (deleted == true) {
                Navigator.pop(context);
                return;
              }
              _refreshTerritory();
              await _loadData();
            },
          ),
        ],
      ),
      body: ContentWidth(
        child: Consumer2<TerritoryRecordsProvider, TerritoryHousesProvider>(
          builder: (context, recordsProvider, housesProvider, child) {
            final records = recordsProvider.territoryRecords;
            final houses = housesProvider.houses;
            final lastRecordDate = context
                .read<StorageService>()
                .getLastTerritoryRecordDate(territory.id);
            final visitsByHouseId = <String, List<Visit>>{};
            for (final visit in context.read<StorageService>().getAllVisits()) {
              final houseId = visit.houseId;
              if (houseId == null || houseId.isEmpty) {
                continue;
              }
              visitsByHouseId.putIfAbsent(houseId, () => []).add(visit);
            }
            for (final visits in visitsByHouseId.values) {
              visits.sort((a, b) => b.date.compareTo(a.date));
            }

            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if ((territory.postalCode != null &&
                        territory.postalCode!.isNotEmpty) ||
                    lastRecordDate != null ||
                    (territory.notes != null && territory.notes!.isNotEmpty))
                  Card(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (territory.postalCode != null &&
                              territory.postalCode!.isNotEmpty)
                            Text(
                              'Индекс: ${territory.postalCode}',
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          if (lastRecordDate != null) ...[
                            if (territory.postalCode != null &&
                                territory.postalCode!.isNotEmpty)
                              const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Theme.of(context)
                                    .colorScheme
                                    .infoBackground,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.calendar_today,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .infoText,
                                    size: 18,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Последняя запись: ${DateFormat('dd.MM.yyyy').format(lastRecordDate)}',
                                      style: TextStyle(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .infoText,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          if (territory.notes != null &&
                              territory.notes!.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Text(
                              'Примечание',
                              style: Theme.of(context).textTheme.titleSmall
                                  ?.copyWith(fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 4),
                            Text(territory.notes!),
                          ],
                        ],
                      ),
                    ),
                  ),
                if (territory.photoPaths.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  Text(
                    'ФОТОГРАФИИ',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.mutedText,
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 120,
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      itemCount: territory.photoPaths.length,
                      itemBuilder: (context, index) {
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: PhotoThumbnail(
                            territory.photoPaths[index],
                            size: 120,
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => PhotoViewerScreen(
                                    photoPaths: territory.photoPaths,
                                    initialIndex: index,
                                  ),
                                ),
                              );
                            },
                          ),
                        );
                      },
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        'ДОМА И КВАРТИРЫ',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: Theme.of(context).colorScheme.mutedText,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _openHouseEditor,
                      icon: const Icon(Icons.add),
                      label: const Text('Добавить'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (housesProvider.isLoading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (houses.isEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          Icon(
                            Icons.home_outlined,
                            size: 40,
                            color: Theme.of(context).colorScheme.mutedText,
                          ),
                          const SizedBox(height: 8),
                          const Text('Пока нет домов или квартир'),
                        ],
                      ),
                    ),
                  )
                else
                  ...houses.map((house) {
                    final linkedVisits =
                        visitsByHouseId[house.id] ?? const <Visit>[];
                    final hasLinkedVisits = linkedVisits.isNotEmpty;
                    final apartmentsCount =
                        house.unitType == HouseUnitType.house
                        ? housesProvider.getApartmentsForHouse(house.id).length
                        : 0;
                    final hasReturnVisit = linkedVisits.any(
                      (visit) => visit.isReturnVisit,
                    );
                    final hasStudy = linkedVisits.any((visit) => visit.isStudy);

                    final colors = Theme.of(context).colorScheme;
                    final status = unitStatus(
                      colors,
                      isHardRefusal: house.isHardRefusal,
                      hasReturnVisit: hasReturnVisit,
                      hasStudy: hasStudy,
                    );
                    final avatarBackground =
                        status?.fill ?? colors.primary.withValues(alpha: 0.1);
                    final avatarIconColor = status?.onFill ?? colors.primary;

                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: avatarBackground,
                          child: Icon(
                            house.unitType == HouseUnitType.house
                                ? Icons.house_outlined
                                : Icons.apartment_outlined,
                            color: avatarIconColor,
                          ),
                        ),
                        title: Text(
                          house.label,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 2),
                            Text(
                              '${house.unitType.displayName} • ${house.language.displayName}',
                            ),
                            if (status != null)
                              Text(
                                status.label,
                                style: TextStyle(
                                  color: status.text,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            if (apartmentsCount > 0)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  'Квартир: $apartmentsCount',
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .primary,
                                        fontWeight: FontWeight.w500,
                                      ),
                                ),
                              ),
                            if (house.latitude != null &&
                                house.longitude != null)
                              const Padding(
                                padding: EdgeInsets.only(top: 4),
                                child: OnMapLabel(),
                              ),
                            if (hasLinkedVisits)
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: TextButton.icon(
                                  onPressed: () =>
                                      _openVisitDetail(linkedVisits.first),
                                  icon: const Icon(Icons.open_in_new, size: 16),
                                  label: Text(
                                    linkedVisits.length == 1
                                        ? 'Есть привязанное посещение'
                                        : 'Привязано посещений: ${linkedVisits.length}',
                                  ),
                                  style: TextButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                    padding: EdgeInsets.zero,
                                    alignment: Alignment.centerLeft,
                                    minimumSize: const Size(0, 44),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        onTap: () =>
                            house.unitType == HouseUnitType.house &&
                                apartmentsCount > 0
                            ? _openHouseDetail(house)
                            : _openHouseEditor(
                                house: house,
                                openInViewMode: true,
                              ),
                        trailing: PopupMenuButton<VoidCallback>(
                          tooltip: 'Действия',
                          onSelected: (action) => action(),
                          itemBuilder: (_) => [
                            if (!hasLinkedVisits && apartmentsCount == 0)
                              PopupMenuItem(
                                value: () =>
                                    _addVisitFromHouse(territory, house),
                                child: const Text('Добавить посещение'),
                              ),
                            if (house.latitude != null &&
                                house.longitude != null)
                              PopupMenuItem(
                                value: () =>
                                    _openRouteToHouse(territory, house),
                                child: const Text('Маршрут'),
                              ),
                            PopupMenuItem(
                              value: () => _deleteHouse(house),
                              child: const Text('Удалить'),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        'ЗАПИСИ',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: Theme.of(context).colorScheme.mutedText,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => AddTerritoryRecordScreen(
                              territoryId: territory.id,
                            ),
                          ),
                        ).then((_) {
                          recordsProvider.loadRecordsForTerritory(territory.id);
                        });
                      },
                      icon: const Icon(Icons.add),
                      label: const Text('Добавить'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (recordsProvider.isLoading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (records.isEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          Icon(
                            Icons.note_add_outlined,
                            size: 40,
                            color: Theme.of(context).colorScheme.mutedText,
                          ),
                          const SizedBox(height: 8),
                          const Text('Нет записей для этого участка'),
                        ],
                      ),
                    ),
                  )
                else
                  ...records.map(
                    (record) => Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: Theme.of(context).colorScheme.primary
                              .withValues(alpha: 0.1),
                          child: Icon(
                            Icons.calendar_today,
                            color: Theme.of(context).colorScheme.primary,
                            size: 20,
                          ),
                        ),
                        title: Text(
                          DateFormat('dd.MM.yyyy').format(record.date),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle:
                            record.notes != null && record.notes!.isNotEmpty
                            ? Text(record.notes!)
                            : null,
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) =>
                                  EditTerritoryRecordScreen(record: record),
                            ),
                          ).then((_) {
                            recordsProvider.loadRecordsForTerritory(
                              territory.id,
                            );
                          });
                        },
                        trailing: IconButton(
                          tooltip: 'Удалить запись',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () {
                            showDialog(
                              context: context,
                              builder: (context) => AlertDialog(
                                title: const Text('Удалить запись?'),
                                content: const Text(
                                  'Вы уверены, что хотите удалить эту запись?',
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(context),
                                    child: const Text('Отмена'),
                                  ),
                                  TextButton(
                                    onPressed: () async {
                                      await recordsProvider
                                          .deleteTerritoryRecord(
                                            record.id,
                                            territory.id,
                                          );
                                      if (context.mounted) {
                                        Navigator.pop(context);
                                      }
                                    },
                                    child: Text(
                                      'Удалить',
                                      style: TextStyle(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .error,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
