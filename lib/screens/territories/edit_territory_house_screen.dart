import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import '../../models/territory_house.dart';
import '../../models/visit.dart';
import '../../providers/territory_houses_provider.dart';
import '../../services/storage_service.dart';
import '../../utils/maps_launcher.dart';
import '../../widgets/custom_app_bar.dart';
import '../visits/add_visit_screen.dart';
import '../visits/visit_detail_screen.dart';
import 'select_house_location_screen.dart';

class EditTerritoryHouseScreen extends StatefulWidget {
  final String territoryId;
  final String territoryFieldNumber;
  final TerritoryHouse? house;
  final String? parentHouseId;
  final HouseUnitType? initialUnitType;
  final bool openInViewMode;

  const EditTerritoryHouseScreen({
    super.key,
    required this.territoryId,
    required this.territoryFieldNumber,
    this.house,
    this.parentHouseId,
    this.initialUnitType,
    this.openInViewMode = false,
  });

  bool get isEditMode => house != null;

  @override
  State<EditTerritoryHouseScreen> createState() =>
      _EditTerritoryHouseScreenState();
}

class _EditTerritoryHouseScreenState extends State<EditTerritoryHouseScreen> {
  static const LatLng _fallbackCenter = LatLng(47.0105, 28.8638);

  final _formKey = GlobalKey<FormState>();
  final ImagePicker _picker = ImagePicker();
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
  late bool _viewMode;
  late bool _geoInitiallyMissing;
  late bool _notesInitiallyEmpty;
  late bool _photosInitiallyEmpty;

  bool get _canEditGeo => !_viewMode || _geoInitiallyMissing;
  bool get _canEditPhotos => !_viewMode || _photosInitiallyEmpty;
  bool get _canEditNotes => !_viewMode || _notesInitiallyEmpty;
  bool get _hasFillableEmptyFields =>
      _geoInitiallyMissing || _photosInitiallyEmpty || _notesInitiallyEmpty;

  bool get _showRangeFields {
    if (_viewMode) return false;
    if (widget.parentHouseId != null) return false;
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
    if (fromText.isEmpty || toText.isEmpty) {
      return 'Заполните оба поля';
    }
    final from = int.tryParse(fromText);
    final to = int.tryParse(toText);
    if (from == null || to == null || from < 1 || to < 1) {
      return 'Только положительные числа';
    }
    if (from > to) {
      return '«От» должно быть ≤ «До»';
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _labelController = TextEditingController(text: widget.house?.label ?? '');
    _notesController = TextEditingController(text: widget.house?.notes ?? '');
    _rangeFromController = TextEditingController();
    _rangeToController = TextEditingController();
    _unitType =
        widget.house?.unitType ??
        widget.initialUnitType ??
        HouseUnitType.house;
    _language = widget.house?.language ?? HouseLanguage.ru;
    _isHardRefusal = widget.house?.isHardRefusal ?? false;
    _latitude = widget.house?.latitude;
    _longitude = widget.house?.longitude;
    _photoPaths = List<String>.from(widget.house?.photoPaths ?? const []);
    _viewMode = widget.isEditMode && widget.openInViewMode;
    _geoInitiallyMissing = _latitude == null || _longitude == null;
    _notesInitiallyEmpty = (widget.house?.notes ?? '').trim().isEmpty;
    _photosInitiallyEmpty = _photoPaths.isEmpty;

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

  Future<void> _pickImage(ImageSource source) async {
    try {
      final XFile? image = await _picker.pickImage(source: source);
      if (image == null) return;

      final Directory appDir = await getApplicationDocumentsDirectory();
      final String fileName = path.basename(image.path);
      final String timestamp = DateTime.now().millisecondsSinceEpoch.toString();
      final String newPath =
          path.join(appDir.path, 'house_${timestamp}_$fileName');

      await File(image.path).copy(newPath);

      if (!mounted) return;
      setState(() {
        _photoPaths.add(newPath);
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Ошибка при загрузке изображения: $e')),
      );
    }
  }

  Future<void> _showImageSourceDialog() async {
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
      await _pickImage(source);
    }
  }

  void _removePhoto(int index) {
    setState(() {
      final photoPath = _photoPaths[index];
      try {
        final file = File(photoPath);
        if (file.existsSync()) {
          file.deleteSync();
        }
      } catch (_) {
        // Ignore.
      }
      _photoPaths.removeAt(index);
    });
  }

  @override
  void dispose() {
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
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось получить геолокацию: $e')),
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

    final LatLng initialCenter =
        markerPoint ?? currentPoint ?? _fallbackCenter;
    final double initialZoom =
        (markerPoint != null || currentPoint != null) ? 16 : 12;

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        height: 220,
        child: Stack(
          children: [
            FlutterMap(
              mapController: _previewMapController,
              options: MapOptions(
                initialCenter: initialCenter,
                initialZoom: initialZoom,
                interactionOptions: const InteractionOptions(
                  flags: InteractiveFlag.pinchZoom | InteractiveFlag.drag,
                ),
                onTap: _canEditGeo ? (_, __) => _openMapSelector() : null,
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
                        width: 22,
                        height: 22,
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.blue,
                            shape: BoxShape.circle,
                            border:
                                Border.all(color: Colors.white, width: 3),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.25),
                                blurRadius: 4,
                              ),
                            ],
                          ),
                        ),
                      ),
                    if (markerPoint != null)
                      Marker(
                        point: markerPoint,
                        width: 44,
                        height: 44,
                        child: const Icon(
                          Icons.location_on,
                          size: 44,
                          color: Colors.red,
                        ),
                      ),
                  ],
                ),
                // Слева и мелким шрифтом: справа внизу кнопка «Открыть карту».
                DefaultTextStyle.merge(
                  style: const TextStyle(fontSize: 11),
                  child: const SimpleAttributionWidget(
                    source: Text('OpenStreetMap contributors'),
                    alignment: Alignment.bottomLeft,
                  ),
                ),
              ],
            ),
            if (_canEditGeo)
              Positioned(
                right: 8,
                bottom: 8,
                child: Material(
                  color: Colors.white,
                  elevation: 2,
                  shape: const CircleBorder(),
                  child: IconButton(
                    tooltip: 'Открыть карту',
                    icon: const Icon(Icons.open_in_full),
                    onPressed: _openMapSelector,
                  ),
                ),
              ),
            if (!hasMarker && _canEditGeo)
              Positioned(
                left: 8,
                top: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.9),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Text(
                    'Нажмите, чтобы выбрать точку',
                    style: TextStyle(fontSize: 12),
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

    final oldPhotos = widget.house?.photoPaths ?? const <String>[];
    for (final oldPhoto in oldPhotos) {
      if (!_photoPaths.contains(oldPhoto)) {
        try {
          final file = File(oldPhoto);
          if (file.existsSync()) {
            await file.delete();
          }
        } catch (_) {
          // Ignore.
        }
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
      parentHouseId: widget.house?.parentHouseId ?? widget.parentHouseId,
      photoPaths: _photoPaths,
    );

    final provider = context.read<TerritoryHousesProvider>();
    final createdApartments = rangeFrom != null && rangeTo != null
        ? (rangeTo - rangeFrom + 1)
        : 0;

    if (widget.isEditMode) {
      await provider.updateTerritoryHouse(payload);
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
    Navigator.pop(context, true);
    final message = widget.isEditMode
        ? 'Дом/квартира обновлены'
        : createdApartments > 0
        ? 'Дом и $createdApartments квартир(ы) добавлены'
        : 'Дом/квартира добавлены';
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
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

  Future<void> _addVisit() async {
    final house = widget.house;
    if (house == null) return;
    final existing = context.read<StorageService>().getVisitsForHouse(house.id);
    if (existing.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Для этой записи уже добавлено посещение'),
        ),
      );
      return;
    }
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => AddVisitScreen(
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
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _delete() async {
    final house = widget.house;
    if (house == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Удалить дом/квартиру?'),
        content: const Text('Запись будет удалена из участка.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Отмена'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Удалить', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    for (final photoPath in _photoPaths) {
      try {
        final file = File(photoPath);
        if (file.existsSync()) {
          await file.delete();
        }
      } catch (_) {
        // Ignore.
      }
    }

    await context.read<TerritoryHousesProvider>().deleteTerritoryHouse(
      house.id,
      house.territoryId,
    );

    if (!mounted) return;
    Navigator.pop(context, true);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Дом/квартира удалены')));
  }

  @override
  Widget build(BuildContext context) {
    final coordinatesText = (_latitude != null && _longitude != null)
        ? '${_latitude!.toStringAsFixed(6)}, ${_longitude!.toStringAsFixed(6)}'
        : 'Геометка не выбрана';

    final linkedVisits = widget.isEditMode
        ? context.read<StorageService>().getVisitsForHouse(widget.house!.id)
        : const <Visit>[];
    final sortedVisits = [...linkedVisits]
      ..sort((a, b) => b.date.compareTo(a.date));

    final canAddVisit =
        widget.isEditMode &&
        linkedVisits.isEmpty &&
        (widget.house!.unitType == HouseUnitType.apartment ||
            context
                .read<StorageService>()
                .getApartmentsForHouse(widget.house!.id)
                .isEmpty);

    return Scaffold(
      appBar: CustomAppBar(
        title: !widget.isEditMode
            ? 'Добавить дом/квартиру'
            : _viewMode
            ? 'Просмотр'
            : 'Редактирование',
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          if (canAddVisit)
            IconButton(
              tooltip: 'Добавить посещение',
              icon: const Icon(Icons.person_add_alt_1),
              onPressed: _addVisit,
            ),
          if (widget.isEditMode)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: _delete,
            ),
          if (_viewMode) ...[
            if (_hasFillableEmptyFields)
              IconButton(
                tooltip: 'Сохранить',
                icon: const Icon(Icons.check),
                onPressed: _save,
              ),
            IconButton(
              tooltip: 'Редактировать',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => setState(() => _viewMode = false),
            ),
          ] else
            IconButton(icon: const Icon(Icons.check), onPressed: _save),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Участок ${widget.territoryFieldNumber}',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _viewMode
                          ? 'Просмотр карточки дома/квартиры'
                          : 'Заполните данные дома или квартиры',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (widget.parentHouseId == null) ...[
              DropdownButtonFormField<HouseUnitType>(
                initialValue: _unitType,
                decoration: InputDecoration(
                  labelText: 'Тип',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                items: HouseUnitType.values
                    .map(
                      (value) => DropdownMenuItem(
                        value: value,
                        child: Text(value.displayName),
                      ),
                    )
                    .toList(),
                onChanged: _viewMode
                    ? null
                    : (value) {
                        if (value == null) return;
                        setState(() {
                          _unitType = value;
                        });
                      },
              ),
              const SizedBox(height: 16),
            ],
            TextFormField(
              controller: _labelController,
              enabled: !_viewMode,
              decoration: InputDecoration(
                labelText: 'Метка (например, дом 12 или кв. 34)',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                prefixIcon: const Icon(Icons.home_outlined),
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Введите метку дома/квартиры';
                }
                return null;
              },
            ),
            if (_showRangeFields) ...[
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'КВАРТИРЫ В ДОМЕ (НЕОБЯЗАТЕЛЬНО)',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: Colors.grey.shade600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Если указать диапазон, квартиры будут созданы автоматически.',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Colors.grey.shade600,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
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
                ),
              ),
            ],
            const SizedBox(height: 16),
            DropdownButtonFormField<HouseLanguage>(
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
              onChanged: _viewMode
                  ? null
                  : (value) {
                      if (value == null) return;
                      setState(() {
                        _language = value;
                      });
                    },
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              value: _isHardRefusal,
              onChanged: _viewMode
                  ? null
                  : (value) {
                      setState(() {
                        _isHardRefusal = value;
                      });
                    },
              title: const Text('Ярый отказ'),
            ),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ГЕОМЕТКА',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: Colors.grey.shade600,
                      ),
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
                        if (_canEditGeo)
                          OutlinedButton.icon(
                            onPressed: _openMapSelector,
                            icon: const Icon(Icons.map_outlined),
                            label: const Text('Выбрать на карте'),
                          ),
                        if (_canEditGeo)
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
                        if (!_viewMode &&
                            _latitude != null &&
                            _longitude != null)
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
              ),
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ФОТО',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: Colors.grey.shade600,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Фотографии хранятся только на вашем устройстве.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    if (_canEditPhotos) ...[
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: _showImageSourceDialog,
                        icon: const Icon(Icons.add_photo_alternate),
                        label: const Text('Добавить фото'),
                      ),
                    ],
                    if (_photoPaths.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: List.generate(_photoPaths.length, (index) {
                          return Stack(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: Image.file(
                                  File(_photoPaths[index]),
                                  width: 100,
                                  height: 100,
                                  fit: BoxFit.cover,
                                ),
                              ),
                              if (!_viewMode)
                                Positioned(
                                  top: 4,
                                  right: 4,
                                  child: CircleAvatar(
                                    radius: 12,
                                    backgroundColor:
                                        Colors.black.withValues(alpha: 0.6),
                                    child: IconButton(
                                      padding: EdgeInsets.zero,
                                      iconSize: 16,
                                      icon: const Icon(
                                        Icons.close,
                                        color: Colors.white,
                                      ),
                                      onPressed: () => _removePhoto(index),
                                    ),
                                  ),
                                ),
                            ],
                          );
                        }),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            if (sortedVisits.isNotEmpty) ...[
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'ПОСЕЩЕНИЯ (${sortedVisits.length})',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: Colors.grey.shade600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ...sortedVisits.map(
                        (v) => ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.person_outline),
                          title: Text(
                            v.personName.isEmpty
                                ? '(без имени)'
                                : v.personName,
                          ),
                          subtitle: Text(
                            DateFormat('dd.MM.yyyy').format(v.date),
                          ),
                          trailing: const Icon(
                            Icons.chevron_right,
                            size: 20,
                          ),
                          onTap: () async {
                            await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => VisitDetailScreen(visit: v),
                              ),
                            );
                            if (!mounted) return;
                            setState(() {});
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            TextFormField(
              controller: _notesController,
              enabled: _canEditNotes,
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
    );
  }
}
