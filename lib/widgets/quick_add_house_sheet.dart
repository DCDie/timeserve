import 'package:material_ui/material_ui.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../models/territory.dart';
import '../models/territory_house.dart';
import '../providers/territories_provider.dart';
import '../providers/territory_houses_provider.dart';
import '../utils/photo_storage.dart';
import 'app_sheet.dart';
import '../screens/territories/territory_common.dart';
import '../services/storage_service.dart';

class QuickAddHouseSheet extends StatefulWidget {
  const QuickAddHouseSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showAppSheet<void>(
      context,
      builder: (_) => const QuickAddHouseSheet(),
    );
  }

  @override
  State<QuickAddHouseSheet> createState() => _QuickAddHouseSheetState();
}

class _QuickAddHouseSheetState extends State<QuickAddHouseSheet> {
  final _formKey = GlobalKey<FormState>();
  final ImagePicker _picker = ImagePicker();
  final TextEditingController _labelController = TextEditingController();
  final TextEditingController _newTerritoryController = TextEditingController();

  Territory? _selectedTerritory;
  bool _createNewTerritory = false;
  HouseUnitType _unitType = HouseUnitType.house;

  double? _latitude;
  double? _longitude;
  String? _photoPath;

  bool _isLocating = false;
  bool _isSaving = false;
  bool _saved = false;
  late final bool _initialCreateNew;
  late final Territory? _initialTerritory;

  bool get _isDirty =>
      _labelController.text.isNotEmpty ||
      _newTerritoryController.text.isNotEmpty ||
      _unitType != HouseUnitType.house ||
      _createNewTerritory != _initialCreateNew ||
      _selectedTerritory != _initialTerritory ||
      _latitude != null ||
      _photoPath != null;

  @override
  void initState() {
    super.initState();
    final territories = context.read<TerritoriesProvider>().territories;
    if (territories.isEmpty) {
      _createNewTerritory = true;
    } else {
      _selectedTerritory = territories.first;
    }
    _initialCreateNew = _createNewTerritory;
    _initialTerritory = _selectedTerritory;
  }

  @override
  void dispose() {
    if (!_saved && _photoPath != null) PhotoStorage.delete([_photoPath!]);
    _labelController.dispose();
    _newTerritoryController.dispose();
    super.dispose();
  }

  Future<void> _captureLocation() async {
    setState(() => _isLocating = true);
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        throw Exception('Службы геолокации отключены');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw Exception('Нет разрешения на геолокацию');
      }
      final position = await Geolocator.getCurrentPosition();
      if (!mounted) return;
      setState(() {
        _latitude = position.latitude;
        _longitude = position.longitude;
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Не удалось получить геолокацию. Включите её и разрешите в настройках.',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isLocating = false);
      }
    }
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final XFile? image = await _picker.pickImage(source: source);
      if (image == null) return;

      final stored = await PhotoStorage.save(image.path, prefix: 'house');

      if (!mounted) {
        PhotoStorage.delete([stored]);
        return;
      }
      _removePhoto();
      setState(() => _photoPath = stored);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Не удалось добавить фото. Разрешите доступ в настройках и повторите.',
          ),
        ),
      );
    }
  }

  Future<void> _showPhotoSourceSheet() async {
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
    if (source != null) {
      await _pickPhoto(source);
    }
  }

  void _removePhoto() {
    final photo = _photoPath;
    if (photo == null) return;
    PhotoStorage.delete([photo]);
    setState(() => _photoPath = null);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);

    try {
      final territoriesProvider = context.read<TerritoriesProvider>();
      final housesProvider = context.read<TerritoryHousesProvider>();

      Territory territory;
      if (_createNewTerritory) {
        final fieldNumber = _newTerritoryController.text.trim();
        final existing = territoriesProvider.territoryByNumber(fieldNumber);
        if (existing != null) {
          territory = existing;
        } else {
          final created = Territory(fieldNumber: fieldNumber);
          await territoriesProvider.addTerritory(created);
          territory = territoriesProvider.territories.firstWhere(
            (t) => t.id == created.id,
            orElse: () => created,
          );
        }
      } else {
        territory = _selectedTerritory!;
      }

      final house = TerritoryHouse(
        territoryId: territory.id,
        unitType: _unitType,
        label: _labelController.text.trim(),
        latitude: _latitude,
        longitude: _longitude,
        photoPaths: _photoPath != null ? [_photoPath!] : null,
      );
      await housesProvider.addTerritoryHouse(house);
      _saved = true;

      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Добавлено: ${_unitType.displayName.toLowerCase()} '
            '«${house.label}» в участок ${territory.fieldNumber}',
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Не удалось сохранить. Повторите попытку.'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final territories = context.watch<TerritoriesProvider>().territories;
    final theme = Theme.of(context);
    final hasGeo = _latitude != null && _longitude != null;
    final hasPhoto = _photoPath != null;

    return Form(
      key: _formKey,
      child: AppSheet(
        title: 'Дом или квартира',
        listenables: [_labelController, _newTerritoryController],
        isDirty: () => _isDirty,
        footer: FilledButton(
          onPressed: _isSaving ? null : _save,
          child: const Text('Сохранить'),
        ),
        children: [
          // Territory selector
          if (territories.isNotEmpty)
            // Подпись и переключатель — один элемент для читалки экрана.
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: Text('Новый участок', style: theme.textTheme.titleSmall),
              value: _createNewTerritory,
              onChanged: (value) {
                setState(() {
                  _createNewTerritory = value;
                  if (!value && _selectedTerritory == null) {
                    _selectedTerritory = territories.first;
                  }
                });
              },
            ),
          const SizedBox(height: 8),
          if (_createNewTerritory)
            TextFormField(
              controller: _newTerritoryController,
              decoration: InputDecoration(
                labelText: 'Номер нового участка',
                prefixIcon: const Icon(Icons.public),
              ),
              validator: (value) {
                if (!_createNewTerritory) return null;
                if (value == null || value.trim().isEmpty) {
                  return 'Введите номер участка';
                }
                return null;
              },
            )
          else
            DropdownButtonFormField<Territory>(
              initialValue: _selectedTerritory,
              isExpanded: true,
              style: Theme.of(context).textTheme.bodyLarge,
              decoration: InputDecoration(
                labelText: 'Участок',
                prefixIcon: const Icon(Icons.public),
              ),
              items: territories
                  .map(
                    (t) => DropdownMenuItem(
                      value: t,
                      child: Text('Участок ${t.fieldNumber}'),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                setState(() => _selectedTerritory = value);
              },
              validator: (value) {
                if (_createNewTerritory) return null;
                if (value == null) return 'Выберите участок';
                return null;
              },
            ),

          const SizedBox(height: 12),

          // Unit type
          Wrap(
            spacing: 8,
            children: [
              for (final (type, label) in const [
                (HouseUnitType.house, 'Дом'),
                (HouseUnitType.apartment, 'Квартира'),
              ])
                ChoiceChip(
                  label: Text(label),
                  selected: _unitType == type,
                  onSelected: (_) => setState(() => _unitType = type),
                ),
            ],
          ),

          const SizedBox(height: 12),

          // Label
          TextFormField(
            controller: _labelController,
            autofocus: false,
            decoration: InputDecoration(
              labelText: _unitType == HouseUnitType.house
                  ? 'Номер дома'
                  : 'Номер квартиры',
              helperText: _unitType == HouseUnitType.house
                  ? 'Например: 12'
                  : 'Например: 34',
              prefixIcon: const Icon(Icons.home_outlined),
              errorMaxLines: 3,
            ),
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Введите метку';
              }
              // Как в основной форме: занятую метку второй раз не заводим.
              final territory = _createNewTerritory
                  ? context.read<TerritoriesProvider>().territoryByNumber(
                      _newTerritoryController.text,
                    )
                  : _selectedTerritory;
              return territory == null
                  ? null
                  : takenHouseError(
                      context.read<StorageService>(),
                      territory.id,
                      _unitType,
                      value,
                    );
            },
            textInputAction: TextInputAction.done,
          ),

          const SizedBox(height: 12),

          // Geolocation + photo quick actions
          _quickTiles(context, hasGeo: hasGeo, hasPhoto: hasPhoto),

          if (hasPhoto) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: StoredPhoto(
                _photoPath!,
                height: 140,
                width: double.infinity,
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Плитки одной высоты, даже когда подпись одной в две строки; при крупном
  /// шрифте — друг под другом, иначе слова рвутся.
  Widget _quickTiles(
    BuildContext context, {
    required bool hasGeo,
    required bool hasPhoto,
  }) {
    final geo = _QuickActionTile(
      icon: hasGeo ? Icons.check_circle : Icons.my_location,
      label: hasGeo ? 'Геометка добавлена' : 'Текущая геолокация',
      isLoading: _isLocating,
      active: hasGeo,
      onTap: _captureLocation,
      onClear: hasGeo
          ? () => setState(() {
              _latitude = null;
              _longitude = null;
            })
          : null,
    );
    final photo = _QuickActionTile(
      icon: hasPhoto ? Icons.check_circle : Icons.add_a_photo_outlined,
      label: hasPhoto ? 'Фото готово' : 'Добавить фото',
      active: hasPhoto,
      onTap: _showPhotoSourceSheet,
      onClear: hasPhoto ? _removePhoto : null,
    );
    if (MediaQuery.textScalerOf(context).scale(1) > 1.3) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [geo, photo],
      );
    }
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Expanded(child: geo),
          Expanded(child: photo),
        ],
      ),
    );
  }
}

class _QuickActionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final bool isLoading;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  const _QuickActionTile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
    this.isLoading = false,
    this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final bg = active
        ? colors.secondaryContainer
        : colors.surfaceContainerHighest;
    final fg = active ? colors.onSecondaryContainer : colors.onSurfaceVariant;

    return Semantics(
      button: true,
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: isLoading ? null : onTap,
          child: Padding(
            padding: EdgeInsets.fromLTRB(12, 16, onClear == null ? 12 : 0, 16),
            child: Row(
              children: [
                if (isLoading)
                  SizedBox.square(
                    dimension: 24,
                    child: LoadingIndicator(color: fg),
                  )
                else
                  Icon(icon, color: fg),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(label, style: TextStyle(color: fg)),
                ),
                if (onClear != null)
                  IconButton(
                    tooltip: 'Очистить',
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                    padding: EdgeInsets.zero,
                    onPressed: onClear,
                    icon: Icon(Icons.close, size: 18, color: fg),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
