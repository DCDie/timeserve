import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/territory_house.dart';
import '../../models/visit.dart';
import '../../providers/territory_houses_provider.dart';
import '../../providers/visits_provider.dart';
import '../../services/storage_service.dart';
import '../../widgets/content_width.dart';
import '../../widgets/ios_controls.dart';
import '../../widgets/ios_glass.dart';
import '../../widgets/custom_app_bar.dart';
import '../../widgets/section_header.dart';
import '../../widgets/status_label.dart';
import '../../widgets/undo_snack_bar.dart';
import '../visits/add_visit_screen.dart';
import 'add_apartments_sheet.dart';
import 'apartment_sheet.dart';
import 'edit_territory_house_screen.dart';
import 'house_widgets.dart';
import 'territory_common.dart';

/// «Дом» держит квартиры, «Квартира» стоит сама по себе.
class HouseDetailScreen extends StatefulWidget {
  final TerritoryHouse house;
  final String territoryFieldNumber;

  const HouseDetailScreen({
    super.key,
    required this.house,
    required this.territoryFieldNumber,
  });

  @override
  State<HouseDetailScreen> createState() => _HouseDetailScreenState();
}

class _HouseDetailScreenState extends State<HouseDetailScreen> {
  bool _unmarkedOnly = false;

  /// Растёт после полной правки, чтобы поле примечания перечитало дом.
  int _revision = 0;

  TerritoryHouse? _find() => context
      .read<StorageService>()
      .getAllTerritoryHouses()
      .where((h) => h.id == widget.house.id)
      .firstOrNull;

  Future<void> _edit(TerritoryHouse house) async {
    final navigator = Navigator.of(context);
    await navigator.push(
      MaterialPageRoute<bool>(
        builder: (_) => EditTerritoryHouseScreen(
          territoryId: house.territoryId,
          territoryFieldNumber: widget.territoryFieldNumber,
          house: house,
        ),
      ),
    );
    if (!mounted) return;
    if (_find() == null) return navigator.pop();
    setState(() => _revision++);
  }

  Future<void> _delete(TerritoryHouse house) async {
    if (!await confirmDeleteHouse(context, house) || !mounted) return;
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final provider = context.read<TerritoryHousesProvider>();
    navigator.pop();
    await provider.deleteTerritoryHouse(house.id, house.territoryId);
    messenger.showSnackBar(SnackBar(content: Text(houseDeletedMessage(house))));
  }

  void _addVisit(TerritoryHouse house) => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => AddVisitScreen(
        initialPersonName:
            'Участок ${widget.territoryFieldNumber} / ${house.label}',
        linkedHouseId: house.id,
        linkedTerritoryId: house.territoryId,
        linkedTerritoryFieldNumber: widget.territoryFieldNumber,
        linkedHouseLabel: house.label,
        source: VisitSource.house,
      ),
    ),
  );

  void _setRefusal(TerritoryHouse house, bool value) {
    final provider = context.read<TerritoryHousesProvider>();
    Future<void> set(bool refusal) {
      house.isHardRefusal = refusal;
      return provider.updateTerritoryHouse(house);
    }

    set(value);
    showUndoSnackBar(
      ScaffoldMessenger.of(context),
      '${houseTitle(house)}: ${value ? 'ярый отказ' : 'отметка снята'}',
      () => set(!value),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TerritoryHousesProvider>();
    context.watch<VisitsProvider>();
    final house = _find() ?? widget.house;
    final apartments = provider.getApartmentsForHouse(house.id);
    final visits = visitsByHouse(context.read<StorageService>().getAllVisits());
    final own = visits[house.id] ?? const <Visit>[];
    final hasApartments = apartments.isNotEmpty;
    // Квартира внутри дома или отдельная квартира квартир не держит.
    final canHaveApartments =
        house.unitType == HouseUnitType.house && house.parentHouseId == null;
    final hasPoint = house.latitude != null && house.longitude != null;
    final language = house.language.displayName.toLowerCase();

    final subtitle = [
      'Участок ${widget.territoryFieldNumber}',
      if (hasApartments)
        countRu(apartments.length, 'квартира', 'квартиры', 'квартир')
      else if (house.unitType == HouseUnitType.house)
        'частный дом',
      language,
    ].join(' · ');

    final top = <Widget>[
      Text(
        subtitle,
        style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        children: [
          if (hasApartments && hasPoint)
            FilledButton.tonalIcon(
              style: tonalStyle(context),
              onPressed: () =>
                  openRoute(context, house, widget.territoryFieldNumber),
              icon: const Icon(Icons.directions_outlined),
              label: const Text('Маршрут'),
            ),
          // AddVisitScreen не даёт второе посещение того же дома.
          if (own.isEmpty)
            FilledButton.tonalIcon(
              style: tonalStyle(context),
              onPressed: () => _addVisit(house),
              icon: const Icon(Icons.person_add_alt_1),
              label: const Text('Добавить посещение'),
            ),
        ],
      ),
      if (!hasApartments) ...[
        RefusalSwitch(
          value: house.isHardRefusal,
          onChanged: (value) => _setRefusal(house, value),
        ),
        const SizedBox(height: 8),
        NoteField(house, key: ValueKey(_revision)),
        const SizedBox(height: 8),
        LocationRow(house, widget.territoryFieldNumber),
        HousePhotos(house),
        if (canHaveApartments) _addApartmentsButton(house),
      ] else ...[
        if (house.isHardRefusal)
          const Align(
            alignment: Alignment.centerLeft,
            child: StatusLabel(VisitStatus.refusal),
          ),
        if ((house.notes ?? '').isNotEmpty) Text(house.notes!),
        if (house.photoPaths.isNotEmpty) HousePhotos(house),
      ],
    ];

    VisitStatus? statusOf(TerritoryHouse a) =>
        unitStatus(a, visits[a.id] ?? const []);
    final shown = [
      for (final a in apartments)
        if (!_unmarkedOnly || statusOf(a) == null) a,
    ];
    final ids = [for (final a in shown) a.id];
    final scaler = MediaQuery.textScalerOf(context);

    return Scaffold(
      appBar: CustomAppBar(
        title: houseTitle(house),
        largeTitle: true,
        actions: [
          IconButton(
            tooltip: 'Править',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => _edit(house),
          ),
          PopupMenuButton<VoidCallback>(
            tooltip: 'Меню: ${houseTitle(house)}',
            onSelected: (action) => action(),
            itemBuilder: (menu) => [
              if (hasApartments && canHaveApartments)
                appMenuItem(
                  menu,
                  value: () => showAddApartmentsSheet(context, house),
                  icon: Icons.add,
                  label: 'Добавить квартиры',
                ),
              appMenuItem(
                menu,
                value: () => _delete(house),
                icon: Icons.delete_outline,
                label: 'Удалить',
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
            if (isIos) SliverToBoxAdapter(child: LargeTitle(houseTitle(house))),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverList.list(children: top),
            ),
            if (hasApartments) ...[
              const SliverToBoxAdapter(child: SectionHeader('Квартиры')),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FilterChip(
                      label: const Text('Без отметки'),
                      selected: _unmarkedOnly,
                      onSelected: (v) => setState(() => _unmarkedOnly = v),
                    ),
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverGrid.builder(
                  gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 72,
                    // Номер растёт вместе со шрифтом, значок — нет.
                    mainAxisExtent: scaler.scale(20) + 36,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                  ),
                  itemCount: shown.length,
                  itemBuilder: (context, i) => _ApartmentCube(
                    label: shown[i].label,
                    status: statusOf(shown[i]),
                    onTap: () => showApartmentSheet(
                      context,
                      house: house,
                      territoryFieldNumber: widget.territoryFieldNumber,
                      ids: ids,
                      index: i,
                    ),
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.all(16),
                sliver: SliverList.list(
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final status in VisitStatus.values)
                          isIos ? _LegendPill(status) : StatusLabel(status),
                        isIos
                            ? const _LegendPill(null)
                            : const Text('Без значка — без отметки'),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (canHaveApartments) _addApartmentsButton(house),
                  ],
                ),
              ),
            ],
            if (own.isNotEmpty)
              SliverList.list(
                children: [
                  const SectionHeader('Посещения'),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: VisitRows(own),
                  ),
                ],
              ),
            SliverPadding(
              padding: EdgeInsets.only(
                bottom: isIos ? 16 + tabBarInset(context) : 32,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _addApartmentsButton(TerritoryHouse house) => Align(
    alignment: Alignment.centerLeft,
    child: FilledButton.tonalIcon(
      style: tonalStyle(context),
      onPressed: () => showAddApartmentsSheet(context, house),
      icon: const Icon(Icons.add),
      label: const Text('Добавить квартиры'),
    ),
  );
}

class _ApartmentCube extends StatelessWidget {
  final String label;
  final VisitStatus? status;
  final VoidCallback onTap;

  const _ApartmentCube({
    required this.label,
    required this.status,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final foreground = status?.foreground(colors) ?? colors.onSurface;
    final radius = BorderRadius.circular(isIos ? 16 : 12);
    return Semantics(
      button: true,
      label: 'Квартира $label: ${status?.label.toLowerCase() ?? 'без отметки'}',
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: status?.background(colors) ?? colors.surfaceContainerLowest,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: status == null && !isIos
              ? BorderSide(color: colors.outlineVariant)
              : BorderSide.none,
        ),
        child: InkWell(
          customBorder: RoundedRectangleBorder(borderRadius: radius),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                children: [
                  Text(
                    label,
                    style: Theme.of(
                      context,
                    ).textTheme.titleMedium?.copyWith(color: foreground),
                  ),
                  if (status != null)
                    Icon(status!.icon, size: 18, color: foreground),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Пункт легенды iOS: белая пилюля, цвет статуса только у значка.
class _LegendPill extends StatelessWidget {
  final VisitStatus? status;

  const _LegendPill(this.status);

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: colors.surfaceContainer,
        shape: const StadiumBorder(),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 4,
          children: [
            if (status != null)
              Icon(status!.icon, size: 18, color: status!.foreground(colors)),
            Flexible(child: Text(status?.label ?? 'Без значка — без отметки')),
          ],
        ),
      ),
    );
  }
}
