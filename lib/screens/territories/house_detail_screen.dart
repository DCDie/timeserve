import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/territory_house.dart';
import '../../models/visit.dart';
import '../../providers/territory_houses_provider.dart';
import '../../services/storage_service.dart';
import '../../widgets/custom_app_bar.dart';
import 'edit_territory_house_screen.dart';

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
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            tooltip: 'Редактировать дом',
            icon: const Icon(Icons.edit_outlined),
            onPressed: _editHouse,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _buildHouseHeader(context),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'КВАРТИРЫ (${apartments.length})',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: Colors.grey.shade600,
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
                      color: Colors.grey.shade500,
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
              gridDelegate:
                  const SliverGridDelegateWithMaxCrossAxisExtent(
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
                  hasReturnVisit:
                      visits.any((visit) => visit.isReturnVisit),
                  hasStudy: visits.any((visit) => visit.isStudy),
                  onTap: () => _openApartment(apt),
                );
              },
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _showAddSheet,
        tooltip: 'Добавить квартиру',
        child: const Icon(Icons.add),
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
                    color: Colors.red.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    'Ярый отказ',
                    style: TextStyle(color: Colors.red, fontSize: 12),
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
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  '📍 ${_house.latitude!.toStringAsFixed(5)}, ${_house.longitude!.toStringAsFixed(5)}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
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
    final primary = Theme.of(context).colorScheme.primary;
    Color? statusColor;
    if (apartment.isHardRefusal) {
      statusColor = Colors.red;
    } else if (hasReturnVisit) {
      statusColor = primary;
    } else if (hasStudy) {
      statusColor = Colors.green;
    }

    final fillColor = statusColor ?? primary.withValues(alpha: 0.08);
    final borderColor =
        statusColor ?? primary.withValues(alpha: 0.25);
    final textColor = statusColor != null ? Colors.white : primary;

    return Material(
      color: fillColor,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: borderColor),
          ),
          child: Center(
            child: Text(
              apartment.label,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: textColor,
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

  String? _validate(String? _) {
    final fromText = _fromController.text.trim();
    final toText = _toController.text.trim();
    if (fromText.isEmpty || toText.isEmpty) return 'Заполните оба поля';
    final from = int.tryParse(fromText);
    final to = int.tryParse(toText);
    if (from == null || to == null || from < 1 || to < 1) {
      return 'Только положительные числа';
    }
    if (from > to) return '«От» должно быть ≤ «До»';
    return null;
  }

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
          children: [
            Expanded(
              child: TextFormField(
                controller: _fromController,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(labelText: 'От'),
                validator: _validate,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextFormField(
                controller: _toController,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(labelText: 'До'),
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
