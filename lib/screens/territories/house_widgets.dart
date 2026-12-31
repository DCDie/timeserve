import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/territory_house.dart';
import '../../models/visit.dart';
import '../../providers/territory_houses_provider.dart';
import '../../utils/photo_storage.dart';
import '../../widgets/ios_glass.dart';
import '../visits/visit_detail_screen.dart';
import 'photo_viewer_screen.dart';
import 'select_house_location_screen.dart';
import 'territory_common.dart';
import '../../widgets/row_group.dart';
import '../../widgets/status_label.dart';

/// Общее для экрана дома и листа квартиры: всё сохраняется сразу.

class VisitRows extends StatelessWidget {
  final List<Visit> visits;

  const VisitRows(this.visits, {super.key});

  @override
  Widget build(BuildContext context) {
    return RowGroup(
      padding: EdgeInsets.zero,
      children: [
        for (final visit in visits)
          ListTile(
            leading: Icon(
              visitStatus(visit).icon,
              // Статус не красится акцентом, которым iOS красит значки строк.
              color: isIos
                  ? visitStatus(visit).foreground(Theme.of(context).colorScheme)
                  : null,
            ),
            title: Text(
              visit.personName.isEmpty ? '(без имени)' : visit.personName,
            ),
            subtitle: Text(
              '${visitStatus(visit).label} · ${dayText(visit.date)}',
            ),
            trailing: Icon(
              Icons.chevron_right,
              color: isIos
                  ? Theme.of(context).colorScheme.onSurfaceVariant
                  : null,
            ),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => VisitDetailScreen(visit: visit),
              ),
            ),
          ),
      ],
    );
  }
}

/// «Ярый отказ»: на iOS строка в белой карточке.
class RefusalSwitch extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;

  const RefusalSwitch({
    super.key,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final row = SwitchListTile.adaptive(
      contentPadding: isIos ? null : EdgeInsets.zero,
      secondary: Icon(
        VisitStatus.refusal.icon,
        color: isIos
            ? VisitStatus.refusal.foreground(Theme.of(context).colorScheme)
            : null,
      ),
      title: const Text('Ярый отказ'),
      value: value,
      onChanged: onChanged,
    );
    return isIos ? RowGroup(padding: EdgeInsets.zero, children: [row]) : row;
  }
}

class NoteField extends StatelessWidget {
  final TerritoryHouse house;

  const NoteField(this.house, {super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.read<TerritoryHousesProvider>();
    return TextFormField(
      initialValue: house.notes,
      minLines: 2,
      maxLines: 5,
      keyboardType: TextInputType.multiline,
      textCapitalization: TextCapitalization.sentences,
      decoration: const InputDecoration(labelText: 'Примечание'),
      onChanged: (value) {
        house.notes = value.trim().isEmpty ? null : value;
        provider.updateTerritoryHouse(house);
      },
    );
  }
}

class LocationRow extends StatelessWidget {
  final TerritoryHouse house;
  final String territoryFieldNumber;

  const LocationRow(this.house, this.territoryFieldNumber, {super.key});

  Future<void> _pick(BuildContext context) async {
    final provider = context.read<TerritoryHousesProvider>();
    final point = await Navigator.push<HouseCoordinates>(
      context,
      MaterialPageRoute(
        builder: (_) => SelectHouseLocationScreen(
          initialLatitude: house.latitude,
          initialLongitude: house.longitude,
        ),
      ),
    );
    if (point == null) return;
    house
      ..latitude = point.latitude
      ..longitude = point.longitude;
    await provider.updateTerritoryHouse(house);
  }

  @override
  Widget build(BuildContext context) {
    final hasPoint = house.latitude != null && house.longitude != null;
    return Wrap(
      spacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(hasPoint ? 'Точка поставлена' : 'Точки нет'),
        TextButton.icon(
          onPressed: () => _pick(context),
          icon: const Icon(Icons.location_on_outlined),
          label: Text(hasPoint ? 'Изменить точку' : 'Поставить точку'),
        ),
        if (hasPoint)
          TextButton.icon(
            onPressed: () => openRoute(context, house, territoryFieldNumber),
            icon: const Icon(Icons.directions_outlined),
            label: const Text('Маршрут'),
          ),
      ],
    );
  }
}

class HousePhotos extends StatelessWidget {
  final TerritoryHouse house;

  const HousePhotos(this.house, {super.key});

  Future<void> _add(BuildContext context) async {
    final provider = context.read<TerritoryHousesProvider>();
    final stored = await pickPhoto(context, 'house');
    if (stored == null) return;
    house.photoPaths = [...house.photoPaths, stored];
    await provider.updateTerritoryHouse(house);
  }

  @override
  Widget build(BuildContext context) {
    final photos = house.photoPaths;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (photos.isNotEmpty)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < photos.length; i++)
                PhotoThumbnail(
                  photos[i],
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => PhotoViewerScreen(
                        photoPaths: photos,
                        initialIndex: i,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        TextButton.icon(
          onPressed: () => _add(context),
          icon: const Icon(Icons.add_a_photo_outlined),
          label: const Text('Фото'),
        ),
      ],
    );
  }
}
