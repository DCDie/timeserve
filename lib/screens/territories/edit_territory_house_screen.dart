import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../models/territory_house.dart';
import '../../providers/territory_houses_provider.dart';
import '../../services/storage_service.dart';
import '../../utils/maps_launcher.dart';
import '../../widgets/custom_app_bar.dart';
import '../../utils/photo_storage.dart';
import '../../utils/status_colors.dart';
import '../../widgets/content_width.dart';
import '../../widgets/unsaved_changes_guard.dart';
import 'form_with_save_button.dart';
import 'select_house_location_screen.dart';
import 'territory_common.dart';

class EditTerritoryHouseScreen extends StatefulWidget {
  final String territoryId;
  final String territoryFieldNumber;
  final TerritoryHouse? house;

  const EditTerritoryHouseScreen({
    super.key,
    required this.territoryId,
    required this.territoryFieldNumber,
    this.house,
  });

  bool get isEditMode => house != null;

  @override
  State<EditTerritoryHouseScreen> createState() =>
      _EditTerritoryHouseScreenState();
}

class _EditTerritoryHouseScreenState extends State<EditTerritoryHouseScreen> {
  static const LatLng _fallbackCenter = LatLng(47.0105, 28.8638);

  final _formKey = GlobalKey<FormState>();
  final MapController _previewMapController = MapController();

  late final TextEditingController _labelController;
  late final TextEditingController _notesController;
  late final TextEditingController _rangeFromController;
  late final TextEditingController _rangeToController;

  late HouseUnitType _unitType;
  late HouseLanguage _language;
  late bool _isHardRefusal;
  late List<String> _photoPaths;
  double? _latitude;
  double? _longitude;
  LatLng? _currentDeviceLocation;
  bool _isLoadingLocation = false;
  bool _saved = false;

  List<String> get _initialPhotos => widget.house?.photoPaths ?? const [];

  bool get _isDirty {
    final house = widget.house;
    return _labelController.text != (house?.label ?? '') ||
        _notesController.text != (house?.notes ?? '') ||
        _rangeFromController.text.isNotEmpty ||
        _rangeToController.text.isNotEmpty ||
        _unitType != (house?.unitType ?? HouseUnitType.house) ||
        _language != (house?.language ?? HouseLanguage.ru) ||
        _isHardRefusal != (house?.isHardRefusal ?? false) ||
        _latitude != house?.latitude ||
        _longitude != house?.longitude ||
        !listEquals(_photoPaths, _initialPhotos);
  }

  bool get _showRangeFields {
    if (widget.house?.parentHouseId != null) return false;
    if (_unitType != HouseUnitType.house) return false;
    if (!widget.isEditMode) return true;
    return context
        .read<StorageService>()
        .getApartmentsForHouse(widget.house!.id)
        .isEmpty;
  }

  String? _validateRangeField(String? _) {
    if (!_showRangeFields) return null;
    final fromText = _rangeFromController.text.trim();
    final toText = _rangeToController.text.trim();
    if (fromText.isEmpty && toText.isEmpty) return null;
    return validateApartmentRange(fromText, toText);
  }

  @override
  void initState() {
    super.initState();
    _labelController = TextEditingController(text: widget.house?.label ?? '');
    _notesController = TextEditingController(text: widget.house?.notes ?? '');
    _rangeFromController = TextEditingController();
    _rangeToController = TextEditingController();
    _unitType = widget.house?.unitType ?? HouseUnitType.house;
    _language = widget.house?.language ?? HouseLanguage.ru;
    _isHardRefusal = widget.house?.isHardRefusal ?? false;
    _latitude = widget.house?.latitude;
    _longitude = widget.house?.longitude;
    _photoPaths = List<String>.from(widget.house?.photoPaths ?? const []);

    _tryFetchDeviceLocationSilently();
  }

  Future<void> _tryFetchDeviceLocationSilently() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return;
      final permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return;
      }
      final position = await Geolocator.getCurrentPosition();
      if (!mounted) return;
      setState(() {
        _currentDeviceLocation = LatLng(position.latitude, position.longitude);
      });
    } catch (_) {
      // Passive lookup, ignore failures.
    }
  }

  void _recenterPreviewMap() {
    final lat = _latitude;
    final lng = _longitude;
    if (lat == null || lng == null) return;
    try {
      _previewMapController.move(LatLng(lat, lng), 17);
    } catch (_) {
      // Controller not attached yet.
    }
  }

  Future<void> _showImageSourceDialog() async {
    final stored = await pickPhoto(context, 'house');
    if (stored == null) return;
    if (!mounted) return PhotoStorage.delete([stored]);
    setState(() => _photoPaths.add(stored));
  }

  void _removePhoto(int index) {
    final photo = _photoPaths[index];
    // Уже сохранённые файлы удаляются только после сохранения формы.
    if (!_initialPhotos.contains(photo)) PhotoStorage.delete([photo]);
    setState(() => _photoPaths.removeAt(index));
  }

  @override
  void dispose() {
    // Фото, выбранные в этой форме, но не сохранённые.
    if (!_saved) {
      PhotoStorage.delete(
        _photoPaths.where((photo) => !_initialPhotos.contains(photo)),
      );
    }
    _labelController.dispose();
    _notesController.dispose();
    _rangeFromController.dispose();
    _rangeToController.dispose();
    super.dispose();
  }

  Future<void> _openMapSelector() async {
    final result = await Navigator.push<HouseCoordinates>(
      context,
      MaterialPageRoute(
        builder: (context) => SelectHouseLocationScreen(
          initialLatitude: _latitude,
          initialLongitude: _longitude,
        ),
      ),
    );

    if (result == null) return;
    setState(() {
      _latitude = result.latitude;
      _longitude = result.longitude;
    });
    _recenterPreviewMap();
  }

  Future<void> _setCurrentLocation() async {
    setState(() {
      _isLoadingLocation = true;
    });

    try {
      final isServiceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!isServiceEnabled) {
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
      setState(() {
        _latitude = position.latitude;
        _longitude = position.longitude;
        _currentDeviceLocation = LatLng(position.latitude, position.longitude);
      });
      _recenterPreviewMap();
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
        setState(() {
          _isLoadingLocation = false;
        });
      }
    }
  }

  Widget _buildPreviewMap() {
    final hasMarker = _latitude != null && _longitude != null;
    final markerPoint = hasMarker ? LatLng(_latitude!, _longitude!) : null;
    final currentPoint = _currentDeviceLocation;
    final colors = Theme.of(context).colorScheme;

    final LatLng initialCenter = markerPoint ?? currentPoint ?? _fallbackCenter;
    final double initialZoom = (markerPoint != null || currentPoint != null)
        ? 16
        : 12;

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        height: 220,
        child: Stack(
          children: [
            // Карта не перехватывает прокрутку страницы; тап открывает выбор.
            GestureDetector(
              onTap: _openMapSelector,
              child: AbsorbPointer(
                child: FlutterMap(
                  mapController: _previewMapController,
                  options: MapOptions(
                    initialCenter: initialCenter,
                    initialZoom: initialZoom,
                    interactionOptions: const InteractionOptions(
                      flags: InteractiveFlag.none,
                    ),
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.timeserve.app',
                    ),
                    MarkerLayer(
                      markers: [
                        if (currentPoint != null)
                          Marker(
                            point: currentPoint,
                            width: 24,
                            height: 24,
                            child: Container(
                              decoration: BoxDecoration(
                                color: colors.primary,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: colors.onPrimary,
                                  width: 4,
                                ),
                              ),
                            ),
                          ),
                        if (markerPoint != null)
                          Marker(
                            point: markerPoint,
                            width: 48,
                            height: 48,
                            child: Icon(
                              Icons.location_on,
                              size: 48,
                              color: colors.error,
                            ),
                          ),
                      ],
                    ),
                    // Слева и мелким шрифтом: справа внизу кнопка «Открыть карту».
                    MediaQuery.withNoTextScaling(
                      child: DefaultTextStyle.merge(
                        style: Theme.of(context).textTheme.labelSmall!,
                        // flutter_map ещё на старом material: цвет темы
                        // до него не доходит.
                        child: SimpleAttributionWidget(
                          backgroundColor: colors.surface,
                          source: const Text('OpenStreetMap contributors'),
                          alignment: Alignment.bottomLeft,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              right: 8,
              bottom: 8,
              child: Material(
                color: Theme.of(context).colorScheme.surfaceContainerHigh,
                shape: const CircleBorder(),
                child: IconButton(
                  tooltip: 'Открыть карту',
                  icon: const Icon(Icons.open_in_full),
                  onPressed: _openMapSelector,
                ),
              ),
            ),
            if (!hasMarker)
              Positioned(
                left: 8,
                top: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Нажмите, чтобы выбрать точку',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    int? rangeFrom;
    int? rangeTo;
    if (_showRangeFields) {
      final fromText = _rangeFromController.text.trim();
      final toText = _rangeToController.text.trim();
      if (fromText.isNotEmpty || toText.isNotEmpty) {
        rangeFrom = int.tryParse(fromText);
        rangeTo = int.tryParse(toText);
      }
    }

    final payload = TerritoryHouse(
      id: widget.house?.id,
      territoryId: widget.territoryId,
      unitType: _unitType,
      label: _labelController.text.trim(),
      notes: _notesController.text.trim().isEmpty
          ? null
          : _notesController.text.trim(),
      latitude: _latitude,
      longitude: _longitude,
      language: _language,
      isHardRefusal: _isHardRefusal,
      parentHouseId: widget.house?.parentHouseId,
      photoPaths: _photoPaths,
      notHomeAt: widget.house?.notHomeAt,
    );

    final provider = context.read<TerritoryHousesProvider>();
    final createdApartments = rangeFrom != null && rangeTo != null
        ? (rangeTo - rangeFrom + 1)
        : 0;

    _saved = true;
    final removedPhotos = _initialPhotos
        .where((photo) => !_photoPaths.contains(photo))
        .toList();

    if (widget.isEditMode) {
      await provider.updateTerritoryHouse(payload);
      PhotoStorage.delete(removedPhotos);
      if (rangeFrom != null && rangeTo != null) {
        await provider.addApartmentsRange(
          parentHouseId: payload.id,
          territoryId: payload.territoryId,
          language: payload.language,
          from: rangeFrom,
          to: rangeTo,
        );
      }
    } else if (rangeFrom != null && rangeTo != null) {
      await provider.addHouseWithApartments(
        payload,
        from: rangeFrom,
        to: rangeTo,
      );
    } else {
      await provider.addTerritoryHouse(payload);
    }

    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.pop(context, true);
    // Хранилище могло оставить тип «дом», если у него есть квартиры.
    final isHouse = payload.unitType == HouseUnitType.house;
    final message = widget.isEditMode
        ? (isHouse ? 'Дом обновлён' : 'Квартира обновлена')
        : createdApartments > 0
        ? 'Дом и $createdApartments '
              '${pluralRu(createdApartments, 'квартира', 'квартиры', 'квартир')} '
              'добавлены'
        : (isHouse ? 'Дом добавлен' : 'Квартира добавлена');
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openRoute() async {
    final lat = _latitude;
    final lng = _longitude;
    if (lat == null || lng == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Сначала выберите геометку')),
      );
      return;
    }

    final label = _labelController.text.trim();
    final opened = await MapsLauncher.openRoute(
      latitude: lat,
      longitude: lng,
      label: label.isEmpty ? null : label,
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

  /// Метка, занятая другим домом участка или квартирой того же дома.
  String? _duplicateError(String label) {
    final house = widget.house;
    bool same(String a) => a.trim().toLowerCase() == label.toLowerCase();
    // Старые двойники не мешают править остальные поля.
    if (house != null && same(house.label) && house.unitType == _unitType) {
      return null;
    }
    final parent = house?.parentHouseId;
    if (parent != null) {
      return context.read<TerritoryHousesProvider>().apartmentExists(
            parent,
            label,
            exceptId: house!.id,
          )
          ? 'Квартира $label уже есть'
          : null;
    }
    final taken = context
        .read<StorageService>()
        .getTopLevelHousesForTerritory(widget.territoryId)
        .where(
          (h) => h.id != house?.id && h.unitType == _unitType && same(h.label),
        )
        .firstOrNull;
    return taken == null ? null : '${houseTitle(taken)} уже есть';
  }

  Future<void> _delete() async {
    final house = widget.house;
    if (house == null) return;

    final confirmed = await confirmDeleteHouse(context, house);
    if (!confirmed || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    await context.read<TerritoryHousesProvider>().deleteTerritoryHouse(
      house.id,
      house.territoryId,
    );

    if (!mounted) return;
    Navigator.pop(context, true);
    messenger.showSnackBar(SnackBar(content: Text(houseDeletedMessage(house))));
  }

  @override
  Widget build(BuildContext context) {
    final coordinatesText = (_latitude != null && _longitude != null)
        ? '${_latitude!.toStringAsFixed(6)}, ${_longitude!.toStringAsFixed(6)}'
        : 'Геометка не выбрана';

    final locked =
        widget.isEditMode &&
        context.read<TerritoryHousesProvider>().hasApartments(widget.house!.id);

    return UnsavedChangesGuard(
      listenables: [
        _labelController,
        _notesController,
        _rangeFromController,
        _rangeToController,
      ],
      isDirty: () => _isDirty,
      child: Scaffold(
        appBar: CustomAppBar(
          title: !widget.isEditMode
              ? 'Добавить дом/квартиру'
              : widget.house!.unitType == HouseUnitType.house
              ? 'Правка дома'
              : 'Правка квартиры',
          leading: IconButton(
            tooltip: 'Назад',
            icon: const Icon(Icons.arrow_back),
            onPressed: () => Navigator.maybePop(context),
          ),
          actions: [
            if (widget.isEditMode)
              PopupMenuButton<VoidCallback>(
                tooltip: 'Меню',
                onSelected: (action) => action(),
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: _delete,
                    child: Text(
                      widget.house!.unitType == HouseUnitType.house
                          ? 'Удалить дом'
                          : 'Удалить квартиру',
                    ),
                  ),
                ],
              ),
          ],
        ),
        body: ContentWidth(
          child: Form(
            key: _formKey,
            child: FormWithSaveButton(
              onSave: _save,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                // Не ListView: он не проверил бы поля, ушедшие за экран.
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Участок ${widget.territoryFieldNumber}',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 16),
                    if (widget.house?.parentHouseId == null) ...[
                      DropdownButtonFormField<HouseUnitType>(
                        isExpanded: true,
                        initialValue: _unitType,
                        decoration: InputDecoration(
                          labelText: 'Тип',
                          helperText: locked
                              ? 'У дома с квартирами тип поменять нельзя: '
                                    'до квартир будет не добраться'
                              : null,
                          helperMaxLines: 6,
                        ),
                        items: HouseUnitType.values
                            .map(
                              (value) => DropdownMenuItem(
                                value: value,
                                child: Text(value.displayName),
                              ),
                            )
                            .toList(),
                        onChanged: locked
                            ? null
                            : (value) {
                                if (value == null) return;
                                setState(() => _unitType = value);
                              },
                      ),
                      const SizedBox(height: 16),
                    ],
                    TextFormField(
                      controller: _labelController,
                      decoration: InputDecoration(
                        labelText: 'Метка (например, дом 12 или кв. 34)',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        prefixIcon: const Icon(Icons.home_outlined),
                        errorMaxLines: 3,
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Введите метку дома/квартиры';
                        }
                        return _duplicateError(value.trim());
                      },
                    ),
                    if (_showRangeFields) ...[
                      const SizedBox(height: 16),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Квартиры в доме (необязательно)',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Если указать диапазон, квартиры будут созданы автоматически.',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.mutedText,
                                ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: TextFormField(
                                  controller: _rangeFromController,
                                  keyboardType: TextInputType.number,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                  ],
                                  decoration: InputDecoration(
                                    labelText: 'Кв. от',
                                    errorMaxLines: 4,
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  validator: _validateRangeField,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: TextFormField(
                                  controller: _rangeToController,
                                  keyboardType: TextInputType.number,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                  ],
                                  decoration: InputDecoration(
                                    labelText: 'Кв. до',
                                    errorMaxLines: 4,
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  validator: _validateRangeField,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 16),
                    DropdownButtonFormField<HouseLanguage>(
                      isExpanded: true,
                      initialValue: _language,
                      decoration: InputDecoration(
                        labelText: 'Язык',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      items: HouseLanguage.values
                          .map(
                            (value) => DropdownMenuItem(
                              value: value,
                              child: Text(value.displayName),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value == null) return;
                        setState(() {
                          _language = value;
                        });
                      },
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      value: _isHardRefusal,
                      onChanged: (value) {
                        setState(() {
                          _isHardRefusal = value;
                        });
                      },
                      title: const Text('Ярый отказ'),
                    ),
                    const SizedBox(height: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Геометка',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 12),
                        _buildPreviewMap(),
                        const SizedBox(height: 12),
                        Text(coordinatesText),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            OutlinedButton.icon(
                              onPressed: _openMapSelector,
                              icon: const Icon(Icons.map_outlined),
                              label: const Text('Выбрать на карте'),
                            ),
                            OutlinedButton.icon(
                              onPressed: _isLoadingLocation
                                  ? null
                                  : _setCurrentLocation,
                              icon: _isLoadingLocation
                                  ? const SizedBox(
                                      height: 16,
                                      width: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.my_location),
                              label: const Text('Текущая геолокация'),
                            ),
                            if (_latitude != null && _longitude != null)
                              OutlinedButton.icon(
                                onPressed: _openRoute,
                                icon: const Icon(Icons.directions_outlined),
                                label: const Text('Маршрут'),
                              ),
                            if (_latitude != null && _longitude != null)
                              TextButton.icon(
                                onPressed: () {
                                  setState(() {
                                    _latitude = null;
                                    _longitude = null;
                                  });
                                },
                                icon: const Icon(Icons.clear),
                                label: const Text('Очистить'),
                              ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Фотографии',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Фотографии хранятся только на вашем устройстве.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: _showImageSourceDialog,
                          icon: const Icon(Icons.add_photo_alternate),
                          label: const Text('Добавить фото'),
                        ),
                        if (_photoPaths.isNotEmpty) ...[
                          const SizedBox(height: 16),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: List.generate(_photoPaths.length, (
                              index,
                            ) {
                              return PhotoThumbnail(
                                _photoPaths[index],
                                onRemove: () => _removePhoto(index),
                              );
                            }),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _notesController,
                      decoration: InputDecoration(
                        labelText: 'Примечание',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        alignLabelWithHint: true,
                      ),
                      maxLines: 5,
                    ),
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
