import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/territory_house.dart';
import '../../models/visit.dart';
import '../../providers/territory_houses_provider.dart';
import '../../providers/visits_provider.dart';
import '../../services/storage_service.dart';
import '../../widgets/app_sheet.dart';
import '../../widgets/ios_controls.dart';
import '../../widgets/ios_glass.dart';
import '../../widgets/row_group.dart';
import '../../widgets/status_label.dart';
import '../visits/add_visit_screen.dart';
import '../visits/talk_sheet.dart';
import 'edit_territory_house_screen.dart';
import 'house_widgets.dart';
import 'territory_common.dart';

/// Квартира снизу. [ids] — квартиры в порядке сетки, для «‹» и «›».
Future<void> showApartmentSheet(
  BuildContext context, {
  required TerritoryHouse house,
  required String territoryFieldNumber,
  required List<String> ids,
  required int index,
}) => showAppSheet<void>(
  context,
  builder: (_) => _ApartmentSheet(house, territoryFieldNumber, ids, index),
);

class _ApartmentSheet extends StatefulWidget {
  final TerritoryHouse house;
  final String territoryFieldNumber;
  final List<String> ids;
  final int initialIndex;

  const _ApartmentSheet(
    this.house,
    this.territoryFieldNumber,
    this.ids,
    this.initialIndex,
  );

  @override
  State<_ApartmentSheet> createState() => _ApartmentSheetState();
}

class _ApartmentSheetState extends State<_ApartmentSheet> {
  late int _index = widget.initialIndex;

  /// Растёт после полной правки, чтобы поля перечитали квартиру.
  int _revision = 0;

  TerritoryHouse? _find(String id) => context
      .read<StorageService>()
      .getApartmentsForHouse(widget.house.id)
      .where((a) => a.id == id)
      .firstOrNull;

  Future<void> _save(TerritoryHouse apartment) =>
      context.read<TerritoryHousesProvider>().updateTerritoryHouse(apartment);

  Future<void> _recordTalk(TerritoryHouse apartment, List<Visit> visits) async {
    final storage = context.read<StorageService>();
    final provider = context.read<TerritoryHousesProvider>();
    // Сколько всего записано по этой квартире.
    int recorded() => storage
        .getVisitsForHouse(apartment.id)
        .fold(0, (n, v) => n + 1 + storage.getVisitRecords(v.id).length);
    final before = recorded();
    if (visits.isEmpty) {
      await Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => AddVisitScreen(
            initialPersonName:
                'Участок ${widget.territoryFieldNumber} / '
                '${widget.house.label}, кв. ${apartment.label}',
            linkedHouseId: apartment.id,
            linkedTerritoryId: apartment.territoryId,
            linkedTerritoryFieldNumber: widget.territoryFieldNumber,
            linkedHouseLabel: apartment.label,
            source: VisitSource.house,
          ),
        ),
      );
    } else {
      await showTalkSheet(context, visit: visits.first);
    }
    // Поговорили — значит, застали.
    if (apartment.notHomeAt != null && recorded() > before) {
      apartment.notHomeAt = null;
      await provider.updateTerritoryHouse(apartment);
    }
  }

  Future<void> _edit(TerritoryHouse apartment) async {
    final navigator = Navigator.of(context);
    await navigator.push(
      MaterialPageRoute<bool>(
        builder: (_) => EditTerritoryHouseScreen(
          territoryId: apartment.territoryId,
          territoryFieldNumber: widget.territoryFieldNumber,
          house: apartment,
        ),
      ),
    );
    if (!mounted) return;
    if (_find(apartment.id) == null) return navigator.pop();
    setState(() => _revision++);
  }

  Future<void> _delete(TerritoryHouse apartment) async {
    if (!await confirmDeleteHouse(context, apartment) || !mounted) return;
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final provider = context.read<TerritoryHousesProvider>();
    navigator.pop();
    await provider.deleteTerritoryHouse(apartment.id, apartment.territoryId);
    messenger.showSnackBar(
      SnackBar(content: Text(houseDeletedMessage(apartment))),
    );
  }

  Widget _neighbour(int index, {required bool next}) {
    final there = index >= 0 && index < widget.ids.length;
    final label = there ? _find(widget.ids[index])?.label : null;
    final onPressed = label == null
        ? null
        : () => setState(() => _index = index);
    final child = Text(
      next ? '${label ?? ''} ›' : '‹ ${label ?? ''}',
      semanticsLabel: label == null ? 'Нет соседней' : 'Квартира $label',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
    final button = isIos
        ? FilledButton.tonal(
            style: tonalStyle(context),
            onPressed: onPressed,
            child: child,
          )
        : OutlinedButton(
            style: OutlinedButton.styleFrom(minimumSize: const Size(64, 48)),
            onPressed: onPressed,
            child: child,
          );
    return Flexible(child: button);
  }

  @override
  Widget build(BuildContext context) {
    context.watch<TerritoryHousesProvider>();
    context.watch<VisitsProvider>();
    final apartment = _find(widget.ids[_index]);
    // Удалена, лист уже закрывается.
    if (apartment == null) return const SizedBox.shrink();
    final visits = context.read<StorageService>().getVisitsForHouse(
      apartment.id,
    );
    final notHome = apartment.notHomeAt;
    final fields = ValueKey('${apartment.id}-$_revision');

    final menu = PopupMenuButton<VoidCallback>(
      tooltip: 'Действия с квартирой',
      icon: isIos ? const Icon(Icons.more_horiz) : null,
      onSelected: (action) => action(),
      itemBuilder: (menu) => [
        appMenuItem(
          menu,
          value: () => _edit(apartment),
          icon: Icons.edit_outlined,
          label: 'Править',
        ),
        appMenuItem(
          menu,
          value: () => _delete(apartment),
          icon: Icons.delete_outline,
          label: 'Удалить',
          destructive: true,
        ),
      ],
    );

    return AppSheet(
      title: houseTitle(apartment),
      iosAction: menu,
      footer: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _neighbour(_index - 1, next: false),
          const SizedBox(width: 8),
          _neighbour(_index + 1, next: true),
        ],
      ),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Участок ${widget.territoryFieldNumber}, '
                '${houseTitle(widget.house).replaceFirst('Дом', 'дом')}',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            if (!isIos) menu,
          ],
        ),
        RefusalSwitch(
          value: apartment.isHardRefusal,
          onChanged: (value) {
            apartment.isHardRefusal = value;
            _save(apartment);
          },
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: FilterChip(
            avatar: Icon(VisitStatus.notHome.icon, size: 18),
            label: Text(
              notHome == null ? 'Не застал' : 'Не застал · ${dayText(notHome)}',
            ),
            selected: notHome != null,
            onSelected: (value) {
              apartment.notHomeAt = value ? DateTime.now() : null;
              _save(apartment);
            },
          ),
        ),
        const SizedBox(height: 8),
        VisitRows(visits),
        const SizedBox(height: 8),
        FilledButton.icon(
          style: largeButtonStyle,
          onPressed: () => _recordTalk(apartment, visits),
          icon: const Icon(Icons.edit_note),
          label: const Text('Записать разговор'),
        ),
        const SizedBox(height: 16),
        if (isIos)
          _LanguageRow(apartment.language, (value) {
            apartment.language = value;
            _save(apartment);
          })
        else
          DropdownButtonFormField<HouseLanguage>(
            key: ValueKey('language-${fields.value}'),
            isExpanded: true,
            style: Theme.of(context).textTheme.bodyLarge,
            initialValue: apartment.language,
            decoration: const InputDecoration(labelText: 'Язык'),
            items: [
              for (final language in HouseLanguage.values)
                DropdownMenuItem(
                  value: language,
                  child: Text(language.displayName),
                ),
            ],
            onChanged: (value) {
              if (value == null) return;
              apartment.language = value;
              _save(apartment);
            },
          ),
        const SizedBox(height: 16),
        KeyedSubtree(key: fields, child: NoteField(apartment)),
        const SizedBox(height: 8),
        LocationRow(apartment, widget.territoryFieldNumber),
        HousePhotos(apartment),
      ],
    );
  }
}

/// iOS: «Язык» строкой с меню вместо выпадающего поля.
class _LanguageRow extends StatelessWidget {
  final HouseLanguage value;
  final ValueChanged<HouseLanguage> onChanged;

  const _LanguageRow(this.value, this.onChanged);

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return RowGroup(
      padding: EdgeInsets.zero,
      children: [
        PopupMenuButton<HouseLanguage>(
          // Подсказка читалась бы вторым «Язык»: подпись задана ниже.
          tooltip: '',
          initialValue: value,
          onSelected: onChanged,
          itemBuilder: (_) => [
            for (final language in HouseLanguage.values)
              PopupMenuItem(value: language, child: Text(language.displayName)),
          ],
          child: Semantics(
            button: true,
            label: 'Язык, ${value.displayName}',
            excludeSemantics: true,
            child: ListTile(
              // Wrap: при крупном шрифте значение уходит на вторую строку.
              title: Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 12,
                children: [
                  const Text('Язык'),
                  Text(value.displayName, style: TextStyle(color: muted)),
                ],
              ),
              trailing: Icon(Icons.unfold_more, color: muted),
            ),
          ),
        ),
      ],
    );
  }
}
