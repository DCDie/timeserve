import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../models/territory.dart';
import '../../models/territory_house.dart';
import '../../models/visit.dart';
import '../../providers/territories_provider.dart';
import '../../providers/territory_houses_provider.dart';
import '../../services/storage_service.dart';
import '../../utils/maps_launcher.dart';
import '../../utils/photo_storage.dart';
import '../../widgets/status_label.dart';

/// «Дом 12», «Квартира 9». Метки свободные: слово добавляется только к номеру.
String houseTitle(TerritoryHouse house) {
  final label = house.label.trim();
  if (RegExp(r'^\d').hasMatch(label)) {
    return '${house.unitType == HouseUnitType.house ? 'Дом' : 'Квартира'} $label';
  }
  return label.isEmpty
      ? house.unitType.displayName
      : '${label[0].toUpperCase()}${label.substring(1)}';
}

String countRu(int n, String one, String few, String many) =>
    '$n ${pluralRu(n, one, few, many)}';

String dayText(DateTime date) => DateFormat(
  date.year == DateTime.now().year ? 'd MMMM' : 'd MMMM y',
  'ru',
).format(date);

VisitStatus visitKind(Visit visit) => visit.isStudy
    ? VisitStatus.study
    : visit.isReturnVisit
    ? VisitStatus.repeat
    : VisitStatus.firstTalk;

/// Одна отметка дома или квартиры; null — без отметки.
VisitStatus? unitStatus(TerritoryHouse house, List<Visit> visits) {
  if (house.isHardRefusal) return VisitStatus.refusal;
  if (visits.any((v) => v.isStudy)) return VisitStatus.study;
  if (visits.any((v) => v.isReturnVisit)) return VisitStatus.repeat;
  if (visits.isNotEmpty) return VisitStatus.firstTalk;
  return house.notHomeAt != null ? VisitStatus.notHome : null;
}

/// Посещения по домам, свежие первыми: один проход на всё построение.
Map<String, List<Visit>> visitsByHouse(Iterable<Visit> visits) {
  final result = <String, List<Visit>>{};
  for (final visit in visits) {
    final id = visit.houseId;
    if (id == null || id.isEmpty) continue;
    result.putIfAbsent(id, () => []).add(visit);
  }
  for (final list in result.values) {
    list.sort((a, b) => b.date.compareTo(a.date));
  }
  return result;
}

/// Строки группой: зазор 2, скругление 16 снаружи и 4 внутри.
class RowGroup extends StatelessWidget {
  final List<Widget> children;

  const RowGroup(this.children, {super.key});

  @override
  Widget build(BuildContext context) {
    const outer = Radius.circular(16);
    const inner = Radius.circular(4);
    return Column(
      children: [
        for (var i = 0; i < children.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: Material(
              color: Theme.of(context).colorScheme.surfaceContainer,
              clipBehavior: Clip.antiAlias,
              borderRadius: BorderRadius.vertical(
                top: i == 0 ? outer : inner,
                bottom: i == children.length - 1 ? outer : inner,
              ),
              child: children[i],
            ),
          ),
      ],
    );
  }
}

String houseDeletedMessage(TerritoryHouse house) =>
    house.unitType == HouseUnitType.house ? 'Дом удалён' : 'Квартира удалена';

Future<bool> _confirmDelete(
  BuildContext context,
  String title,
  String content,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(content),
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

/// Спрашивает про удаление дома вместе с его квартирами.
Future<bool> confirmDeleteHouse(BuildContext context, TerritoryHouse house) {
  final count = context
      .read<StorageService>()
      .getApartmentsForHouse(house.id)
      .length;
  final title = houseTitle(
    house,
  ).replaceFirst('Дом', 'дом').replaceFirst('Квартира', 'квартиру');
  final apartments = count == 0
      ? ''
      : ' и ${countRu(count, 'квартиру', 'квартиры', 'квартир')}';
  return _confirmDelete(
    context,
    'Удалить $title$apartments?',
    'Фото будут удалены, посещения сохранятся.',
  );
}

/// Спрашивает и удаляет участок; true, если удалён.
Future<bool> deleteTerritoryWithConfirm(
  BuildContext context,
  Territory territory,
) async {
  final storage = context.read<StorageService>();
  final all = storage.getHousesForTerritory(territory.id);
  final houses = all.where((h) => h.parentHouseId == null).length;
  final apartments = all.length - houses;
  final records = storage.getTerritoryRecords(territory.id).length;
  final hasPhotos =
      territory.photoPaths.isNotEmpty ||
      all.any((h) => h.photoPaths.isNotEmpty);
  final gone = [
    if (houses > 0) countRu(houses, 'дом', 'дома', 'домов'),
    if (apartments > 0) countRu(apartments, 'квартира', 'квартиры', 'квартир'),
    if (records > 0) countRu(records, 'запись', 'записи', 'записей'),
    if (hasPhotos) 'фото',
  ];
  final confirmed = await _confirmDelete(
    context,
    'Удалить участок ${territory.fieldNumber}?',
    gone.isEmpty
        ? 'В участке нет домов и записей. Посещения сохранятся.'
        : 'Будет удалено: ${gone.join(', ')}. Посещения сохранятся.',
  );
  if (!confirmed || !context.mounted) return false;
  final messenger = ScaffoldMessenger.of(context);
  await context.read<TerritoriesProvider>().deleteTerritory(territory.id);
  messenger.showSnackBar(const SnackBar(content: Text('Участок удалён')));
  return true;
}

/// Сообщение диалогом: snackbar из-под листа не виден.
Future<void> showNotice(BuildContext context, String text) => showDialog<void>(
  context: context,
  builder: (context) => AlertDialog(
    content: Text(text),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Понятно'),
      ),
    ],
  ),
);

Future<void> openRoute(
  BuildContext context,
  TerritoryHouse house,
  String territoryFieldNumber,
) async {
  final opened = await MapsLauncher.openRoute(
    latitude: house.latitude!,
    longitude: house.longitude!,
    label: 'Участок $territoryFieldNumber / ${house.label}',
  );
  if (!opened && context.mounted) {
    await showNotice(
      context,
      'Не удалось открыть карты для построения маршрута',
    );
  }
}

/// Камера или галерея; возвращает имя сохранённого файла.
Future<String?> pickPhoto(BuildContext context, String prefix) async {
  final source = await showModalBottomSheet<ImageSource>(
    context: context,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.camera_alt),
            title: const Text('Камера'),
            onTap: () => Navigator.pop(context, ImageSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library),
            title: const Text('Галерея'),
            onTap: () => Navigator.pop(context, ImageSource.gallery),
          ),
        ],
      ),
    ),
  );
  if (source == null) return null;
  try {
    final image = await ImagePicker().pickImage(source: source);
    if (image == null) return null;
    return await PhotoStorage.save(image.path, prefix: prefix);
  } catch (_) {
    if (context.mounted) {
      await showNotice(
        context,
        'Не удалось добавить фото. Разрешите доступ в настройках и повторите.',
      );
    }
    return null;
  }
}
