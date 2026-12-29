import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/territory_house.dart';
import '../../models/visit.dart';
import '../../providers/territory_houses_provider.dart';
import '../../services/storage_service.dart';
import '../../widgets/custom_app_bar.dart';
import '../../utils/status_colors.dart';
import '../../widgets/content_width.dart';
import 'edit_territory_house_screen.dart';

/// Статус дома или квартиры: не только цветом, но и текстом и значком.
({String label, IconData icon, Color fill, Color onFill, Color text})?
unitStatus(
  ColorScheme colors, {
  required bool isHardRefusal,
  required bool hasReturnVisit,
  required bool hasStudy,
}) {
  if (isHardRefusal) {
    return (
      label: 'Ярый отказ',
      icon: Icons.block,
      fill: Colors.red.shade700,
      onFill: Colors.white,
      text: colors.error,
    );
  }
  if (hasReturnVisit) {
    return (
      label: 'Повторное посещение',
      icon: Icons.replay,
      fill: colors.primary,
      onFill: colors.onPrimary,
      text: colors.primary,
    );
  }
  if (hasStudy) {
    return (
      label: 'Изучение',
      icon: Icons.menu_book,
      fill: Colors.green.shade800,
      onFill: Colors.white,
      text: colors.successText,
    );
  }
  return null;
}

String houseDeletedMessage(TerritoryHouse house) =>
    house.unitType == HouseUnitType.house ? 'Дом удалён' : 'Квартира удалена';

/// Спрашивает про удаление дома вместе с его квартирами.
Future<bool> confirmDeleteHouse(
  BuildContext context,
  TerritoryHouse house,
) async {
  final count = context
      .read<StorageService>()
      .getApartmentsForHouse(house.id)
      .length;
  final isHouse = house.unitType == HouseUnitType.house;
  // Метка «дом 12» или «кв. 34» уже называет, что удаляется.
  final named = RegExp(r'^(дом|кв)', caseSensitive: false);
  final name = named.hasMatch(house.label)
      ? house.label.replaceFirst('Дом', 'дом')
      : '${isHouse ? 'дом' : 'квартиру'} ${house.label}';
  final apartments = count == 0
      ? ''
      : ' и $count ${pluralRu(count, 'квартиру', 'квартиры', 'квартир')}';
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text('Удалить $name$apartments?'),
      content: const Text('Фото будут удалены, посещения сохранятся.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Отмена'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(
            'Удалить',
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
      ],
    ),
  );
  return confirmed == true;
}

class OnMapLabel extends StatelessWidget {
  const OnMapLabel({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.location_on_outlined,
          size: 16,
          color: Theme.of(context).colorScheme.mutedText,
        ),
        const SizedBox(width: 4),
        Text('На карте', style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}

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
  late TerritoryHouse _house;

  @override
  void initState() {
    super.initState();
    _house = widget.house;
  }

  Future<void> _editHouse() async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => EditTerritoryHouseScreen(
          territoryId: _house.territoryId,
          territoryFieldNumber: widget.territoryFieldNumber,
          house: _house,
          openInViewMode: true,
        ),
      ),
    );
    if (changed != true || !mounted) return;
    final storage = context.read<StorageService>();
    final refreshed = storage
        .getTopLevelHousesForTerritory(_house.territoryId)
        .where((h) => h.id == _house.id)
        .firstOrNull;
    if (refreshed != null) {
      setState(() {
        _house = refreshed;
      });
    } else {
      if (mounted) Navigator.pop(context, true);
    }
  }

  Future<void> _openApartment(TerritoryHouse apartment) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => EditTerritoryHouseScreen(
          territoryId: _house.territoryId,
          territoryFieldNumber: widget.territoryFieldNumber,
          house: apartment,
          openInViewMode: true,
        ),
      ),
    );
    if (changed == true && mounted) setState(() {});
  }

  Future<void> _showAddSheet() async {
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.add),
              title: const Text('Одна квартира'),
              onTap: () => Navigator.pop(context, 'single'),
            ),
            ListTile(
              leading: const Icon(Icons.format_list_numbered),
              title: const Text('Диапазон квартир'),
              onTap: () => Navigator.pop(context, 'range'),
            ),
          ],
        ),
      ),
    );

    if (!mounted || action == null) return;
    if (action == 'single') {
      await _addSingleApartment();
    } else if (action == 'range') {
      await _addApartmentRange();
    }
  }

  Future<void> _addSingleApartment() async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => EditTerritoryHouseScreen(
          territoryId: _house.territoryId,
          territoryFieldNumber: widget.territoryFieldNumber,
          parentHouseId: _house.id,
          initialUnitType: HouseUnitType.apartment,
        ),
      ),
    );
    if (changed == true && mounted) setState(() {});
  }

  Future<void> _addApartmentRange() async {
    final result = await showDialog<_RangeResult>(
      context: context,
      builder: (context) => const _ApartmentRangeDialog(),
    );
    if (!mounted || result == null) return;

    await context.read<TerritoryHousesProvider>().addApartmentsRange(
      parentHouseId: _house.id,
      territoryId: _house.territoryId,
      language: _house.language,
      from: result.from,
      to: result.to,
    );
    if (!mounted) return;
    setState(() {});
    final count = result.to - result.from + 1;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('Добавлено квартир: $count')));
  }

  @override
  Widget build(BuildContext context) {
    final apartments = context
        .watch<TerritoryHousesProvider>()
        .getApartmentsForHouse(_house.id);
    final visitsByHouseId = <String, List<Visit>>{};
    for (final visit in context.read<StorageService>().getAllVisits()) {
      final id = visit.houseId;
      if (id == null || id.isEmpty) continue;
      visitsByHouseId.putIfAbsent(id, () => []).add(visit);
    }

    return Scaffold(
      appBar: CustomAppBar(
        title: _house.label,
        leading: IconButton(
          tooltip: 'Назад',
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.maybePop(context),
        ),
        actions: [
          IconButton(
            tooltip: 'Редактировать дом',
            icon: const Icon(Icons.edit_outlined),
            onPressed: _editHouse,
          ),
        ],
      ),
      body: ContentWidth(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _buildHouseHeader(context),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'КВАРТИРЫ (${apartments.length})',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.mutedText,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (apartments.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      Icon(
                        Icons.apartment_outlined,
                        size: 40,
                        color: Theme.of(context).colorScheme.mutedText,
                      ),
                      const SizedBox(height: 8),
                      const Text('В этом доме ещё нет квартир'),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: _showAddSheet,
                        icon: const Icon(Icons.add),
                        label: const Text('Добавить'),
                      ),
                    ],
                  ),
                ),
              )
            else
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 80,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 1,
                ),
                itemCount: apartments.length,
                itemBuilder: (context, index) {
                  final apt = apartments[index];
                  final visits = visitsByHouseId[apt.id] ?? const <Visit>[];
                  return _ApartmentCube(
                    apartment: apt,
                    hasReturnVisit: visits.any((visit) => visit.isReturnVisit),
                    hasStudy: visits.any((visit) => visit.isStudy),
                    onTap: () => _openApartment(apt),
                  );
                },
              ),
            if (apartments.isNotEmpty)
              _buildLegend(apartments, visitsByHouseId),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _showAddSheet,
        tooltip: 'Добавить квартиру',
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildLegend(
    List<TerritoryHouse> apartments,
    Map<String, List<Visit>> visitsByHouseId,
  ) {
    final colors = Theme.of(context).colorScheme;
    final used = {
      for (final apt in apartments)
        unitStatus(
          colors,
          isHardRefusal: apt.isHardRefusal,
          hasReturnVisit: (visitsByHouseId[apt.id] ?? const <Visit>[]).any(
            (visit) => visit.isReturnVisit,
          ),
          hasStudy: (visitsByHouseId[apt.id] ?? const <Visit>[]).any(
            (visit) => visit.isStudy,
          ),
        ),
    }.nonNulls;
    return Padding(
      // Место под кнопкой «+».
      padding: const EdgeInsets.only(top: 12, bottom: 72),
      child: Wrap(
        spacing: 16,
        runSpacing: 8,
        children: [
          for (final status in used)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(
                  radius: 10,
                  backgroundColor: status.fill,
                  child: Icon(status.icon, size: 14, color: status.onFill),
                ),
                const SizedBox(width: 6),
                Text(status.label),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildHouseHeader(BuildContext context) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: Theme.of(
                    context,
                  ).colorScheme.primary.withValues(alpha: 0.1),
                  child: Icon(
                    _house.unitType == HouseUnitType.house
                        ? Icons.house_outlined
                        : Icons.apartment_outlined,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _house.label,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        '${_house.unitType.displayName} • ${_house.language.displayName}',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (_house.isHardRefusal)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.errorContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'Ярый отказ',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onErrorContainer,
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
            if (_house.notes != null && _house.notes!.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                'Примечание',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(_house.notes!),
            ],
            if (_house.latitude != null && _house.longitude != null)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: OnMapLabel(),
              ),
          ],
        ),
      ),
    );
  }
}

class _ApartmentCube extends StatelessWidget {
  final TerritoryHouse apartment;
  final bool hasReturnVisit;
  final bool hasStudy;
  final VoidCallback onTap;

  const _ApartmentCube({
    required this.apartment,
    required this.hasReturnVisit,
    required this.hasStudy,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final status = unitStatus(
      colors,
      isHardRefusal: apartment.isHardRefusal,
      hasReturnVisit: hasReturnVisit,
      hasStudy: hasStudy,
    );

    final fillColor = status?.fill ?? colors.primary.withValues(alpha: 0.08);
    final borderColor = status?.fill ?? colors.primary.withValues(alpha: 0.25);
    final textColor = status?.onFill ?? colors.primary;

    return Semantics(
      button: true,
      label: [
        'Квартира ${apartment.label}',
        if (status != null) status.label.toLowerCase(),
      ].join(', '),
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: fillColor,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: borderColor),
            ),
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  children: [
                    Text(
                      apartment.label,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: textColor,
                      ),
                    ),
                    if (status != null)
                      Icon(status.icon, size: 16, color: textColor),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RangeResult {
  final int from;
  final int to;
  const _RangeResult(this.from, this.to);
}

class _ApartmentRangeDialog extends StatefulWidget {
  const _ApartmentRangeDialog();

  @override
  State<_ApartmentRangeDialog> createState() => _ApartmentRangeDialogState();
}

class _ApartmentRangeDialogState extends State<_ApartmentRangeDialog> {
  final _formKey = GlobalKey<FormState>();
  final _fromController = TextEditingController();
  final _toController = TextEditingController();

  @override
  void dispose() {
    _fromController.dispose();
    _toController.dispose();
    super.dispose();
  }

  String? _validate(String? _) =>
      validateApartmentRange(_fromController.text, _toController.text);

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(
      context,
      _RangeResult(
        int.parse(_fromController.text.trim()),
        int.parse(_toController.text.trim()),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Диапазон квартир'),
      content: Form(
        key: _formKey,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextFormField(
                controller: _fromController,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'От',
                  errorMaxLines: 4,
                ),
                validator: _validate,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextFormField(
                controller: _toController,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'До',
                  errorMaxLines: 4,
                ),
                validator: _validate,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Отмена'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Создать')),
      ],
    );
  }
}
