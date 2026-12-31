import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/territory_house.dart';
import '../../providers/territory_houses_provider.dart';
import '../../widgets/app_sheet.dart';
import 'territory_common.dart';

/// «Квартиры 20–24, 30»: соседние номера одним диапазоном.
String _ranges(List<int> numbers) {
  final runs = <(int, int)>[];
  for (final n in numbers) {
    runs.isNotEmpty && n == runs.last.$2 + 1
        ? runs.last = (runs.last.$1, n)
        : runs.add((n, n));
  }
  return runs
      .map((r) => r.$1 == r.$2 ? '${r.$1}' : '${r.$1}–${r.$2}')
      .join(', ');
}

Future<void> showAddApartmentsSheet(
  BuildContext context,
  TerritoryHouse house,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final added = await showAppSheet<int>(
    context,
    builder: (_) => _AddApartmentsSheet(house),
  );
  if (added == null) return;
  messenger.showSnackBar(
    SnackBar(
      content: Text(
        'Добавлено: ${countRu(added, 'квартира', 'квартиры', 'квартир')}',
      ),
    ),
  );
}

class _AddApartmentsSheet extends StatefulWidget {
  final TerritoryHouse house;

  const _AddApartmentsSheet(this.house);

  @override
  State<_AddApartmentsSheet> createState() => _AddApartmentsSheetState();
}

class _AddApartmentsSheetState extends State<_AddApartmentsSheet> {
  final _label = TextEditingController();
  final _from = TextEditingController();
  final _to = TextEditingController();
  bool _many = false;
  String? _error;

  @override
  void dispose() {
    _label.dispose();
    _from.dispose();
    _to.dispose();
    super.dispose();
  }

  bool get _exists => context.read<TerritoryHousesProvider>().apartmentExists(
    widget.house.id,
    _label.text,
  );

  ({List<int> added, List<int> skipped})? get _plan {
    if (validateApartmentRange(_from.text, _to.text) != null) return null;
    return planApartmentRange(
      context
          .read<TerritoryHousesProvider>()
          .getApartmentsForHouse(widget.house.id)
          .map((a) => a.label),
      int.parse(_from.text.trim()),
      int.parse(_to.text.trim()),
    );
  }

  /// Что будет создано и что пропущено — до сохранения.
  String get _preview {
    if (!_many) {
      final label = _label.text.trim();
      if (label.isEmpty) return '';
      return _exists ? 'Квартира $label уже есть' : 'Добавим $label';
    }
    final plan = _plan;
    if (plan == null) return '';
    if (plan.skipped.isEmpty) return 'Добавим ${_ranges(plan.added)}';
    final word = plan.skipped.length == 1 ? 'Квартира' : 'Квартиры';
    final skipped = '$word ${_ranges(plan.skipped)} уже есть';
    return plan.added.isEmpty
        ? skipped
        : '$skipped, добавим ${_ranges(plan.added)}';
  }

  Future<void> _save() async {
    final provider = context.read<TerritoryHousesProvider>();
    final house = widget.house;
    final String? error;
    if (_many) {
      error =
          validateApartmentRange(_from.text, _to.text) ??
          (_plan!.added.isEmpty ? 'Добавлять нечего' : null);
    } else {
      error = _label.text.trim().isEmpty
          ? 'Укажите номер квартиры'
          : _exists
          ? 'Такая квартира уже есть'
          : null;
    }
    if (error != null) return setState(() => _error = error);

    final navigator = Navigator.of(context);
    if (_many) {
      final result = await provider.addApartmentsRange(
        parentHouseId: house.id,
        territoryId: house.territoryId,
        language: house.language,
        from: int.parse(_from.text.trim()),
        to: int.parse(_to.text.trim()),
      );
      navigator.pop(result.created);
    } else {
      await provider.addTerritoryHouse(
        TerritoryHouse(
          territoryId: house.territoryId,
          parentHouseId: house.id,
          unitType: HouseUnitType.apartment,
          label: _label.text.trim(),
          language: house.language,
        ),
      );
      navigator.pop(1);
    }
  }

  Widget _field(TextEditingController controller, String label, bool digits) =>
      TextField(
        controller: controller,
        keyboardType: digits ? TextInputType.number : TextInputType.text,
        inputFormatters: digits
            ? [FilteringTextInputFormatter.digitsOnly]
            : null,
        decoration: InputDecoration(labelText: label),
        onChanged: (_) => setState(() => _error = null),
      );

  @override
  Widget build(BuildContext context) {
    final preview = _preview;
    return AppSheet(
      title: 'Добавить квартиры',
      // Сохранённое закрывается через pop, вопрос его не касается.
      isDirty: () => [_label, _from, _to].any((c) => c.text.isNotEmpty),
      listenables: [_label, _from, _to],
      footer: FilledButton(onPressed: _save, child: const Text('Сохранить')),
      children: [
        Wrap(
          spacing: 8,
          children: [
            for (final (many, label) in const [
              (false, 'Одна'),
              (true, 'Несколько'),
            ])
              ChoiceChip(
                label: Text(label),
                selected: _many == many,
                onSelected: (_) => setState(() {
                  _many = many;
                  _error = null;
                }),
              ),
          ],
        ),
        const SizedBox(height: 16),
        if (_many)
          Row(
            children: [
              Expanded(child: _field(_from, 'От', true)),
              const SizedBox(width: 8),
              Expanded(child: _field(_to, 'До', true)),
            ],
          )
        else
          _field(_label, 'Номер квартиры', false),
        if (preview.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Semantics(liveRegion: true, child: Text(preview)),
          ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
      ],
    );
  }
}
