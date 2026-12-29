import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../models/territory.dart';
import '../models/territory_house.dart';
import '../providers/territories_provider.dart';
import '../providers/territory_houses_provider.dart';
import '../utils/photo_storage.dart';
import '../utils/status_colors.dart';
import 'unsaved_changes_guard.dart';

class QuickAddHouseSheet extends StatefulWidget {
  const QuickAddHouseSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      // Свайп вниз закрыл бы форму без вопроса о несохранённом.
      enableDrag: false,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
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
        final existing = territoriesProvider.territories
            .where((t) => t.fieldNumber.trim() == fieldNumber)
            .firstOrNull;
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

    return UnsavedChangesGuard(
      listenables: [_labelController, _newTerritoryController],
      isDirty: () => _isDirty,
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 8,
          bottom: MediaQuery.viewInsetsOf(context).bottom + 16,
        ),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Быстро добавить',
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Закрыть',
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.maybePop(context),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Дом или квартира — за пару касаний',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.mutedText,
                  ),
                ),
                const SizedBox(height: 16),

                // Territory selector
                if (territories.isNotEmpty)
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _createNewTerritory
                              ? 'Новый участок'
                              : 'Существующий участок',
                          style: theme.textTheme.titleSmall,
                        ),
                      ),
                      Switch(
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
                    ],
                  ),
                const SizedBox(height: 8),
                if (_createNewTerritory)
                  TextFormField(
                    controller: _newTerritoryController,
                    decoration: InputDecoration(
                      labelText: 'Номер нового участка',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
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
                    decoration: InputDecoration(
                      labelText: 'Участок',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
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
                SegmentedButton<HouseUnitType>(
                  segments: const [
                    ButtonSegment(
                      value: HouseUnitType.house,
                      label: Text('Дом'),
                      icon: Icon(Icons.house_outlined),
                    ),
                    ButtonSegment(
                      value: HouseUnitType.apartment,
                      label: Text('Квартира'),
                      icon: Icon(Icons.apartment_outlined),
                    ),
                  ],
                  selected: {_unitType},
                  onSelectionChanged: (set) {
                    setState(() => _unitType = set.first);
                  },
                ),

                const SizedBox(height: 12),

                // Label
                TextFormField(
                  controller: _labelController,
                  autofocus: false,
                  decoration: InputDecoration(
                    labelText: _unitType == HouseUnitType.house
                        ? 'Номер дома (например, 12)'
                        : 'Номер квартиры (например, 34)',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    prefixIcon: const Icon(Icons.home_outlined),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Введите метку';
                    }
                    return null;
                  },
                  textInputAction: TextInputAction.done,
                ),

                const SizedBox(height: 12),

                // Geolocation + photo quick actions
                Row(
                  children: [
                    Expanded(
                      child: _QuickActionTile(
                        icon: hasGeo ? Icons.check_circle : Icons.my_location,
                        label: hasGeo
                            ? 'Геометка добавлена'
                            : 'Текущая геолокация',
                        isLoading: _isLocating,
                        active: hasGeo,
                        onTap: _captureLocation,
                        onClear: hasGeo
                            ? () => setState(() {
                                _latitude = null;
                                _longitude = null;
                              })
                            : null,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _QuickActionTile(
                        icon: hasPhoto
                            ? Icons.check_circle
                            : Icons.add_a_photo_outlined,
                        label: hasPhoto ? 'Фото готово' : 'Добавить фото',
                        active: hasPhoto,
                        onTap: _showPhotoSourceSheet,
                        onClear: hasPhoto ? _removePhoto : null,
                      ),
                    ),
                  ],
                ),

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

                const SizedBox(height: 20),

                FilledButton.icon(
                  onPressed: _isSaving ? null : _save,
                  icon: _isSaving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.check),
                  label: const Text('Сохранить'),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ],
            ),
          ),
        ),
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
    final primary = Theme.of(context).colorScheme.primary;
    final colors = Theme.of(context).colorScheme;
    final bg = active
        ? primary.withValues(alpha: 0.12)
        : colors.surfaceContainerHighest;
    final fg = active ? primary : colors.onSurfaceVariant;

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: isLoading ? null : onTap,
        child: Padding(
          padding: EdgeInsets.fromLTRB(12, 14, onClear == null ? 12 : 0, 14),
          child: Row(
            children: [
              if (isLoading)
                SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2, color: fg),
                )
              else
                Icon(icon, color: fg),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(color: fg, fontWeight: FontWeight.w600),
                ),
              ),
              if (onClear != null)
                IconButton(
                  tooltip: 'Очистить',
                  constraints: const BoxConstraints(
                    minWidth: 44,
                    minHeight: 44,
                  ),
                  padding: EdgeInsets.zero,
                  onPressed: onClear,
                  icon: Icon(Icons.close, size: 18, color: fg),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
