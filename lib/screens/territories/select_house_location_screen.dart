import 'package:material_ui/material_ui.dart';
import '../../utils/status_colors.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../../widgets/custom_app_bar.dart';
import '../../widgets/ios_glass.dart';

class HouseCoordinates {
  final double latitude;
  final double longitude;

  const HouseCoordinates({required this.latitude, required this.longitude});
}

class SelectHouseLocationScreen extends StatefulWidget {
  final double? initialLatitude;
  final double? initialLongitude;

  const SelectHouseLocationScreen({
    super.key,
    this.initialLatitude,
    this.initialLongitude,
  });

  @override
  State<SelectHouseLocationScreen> createState() =>
      _SelectHouseLocationScreenState();
}

class _SelectHouseLocationScreenState extends State<SelectHouseLocationScreen> {
  static const LatLng _fallbackCenter = LatLng(47.0105, 28.8638);

  final MapController _mapController = MapController();
  LatLng? _selectedPoint;
  bool _isLoadingLocation = false;

  LatLng get _initialCenter {
    if (widget.initialLatitude != null && widget.initialLongitude != null) {
      return LatLng(widget.initialLatitude!, widget.initialLongitude!);
    }
    return _fallbackCenter;
  }

  Future<void> _pickCurrentLocation() async {
    setState(() {
      _isLoadingLocation = true;
    });

    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        throw Exception('Службы геолокации отключены на устройстве');
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw Exception('Нет доступа к геолокации');
      }

      final position = await Geolocator.getCurrentPosition();
      final point = LatLng(position.latitude, position.longitude);
      setState(() {
        _selectedPoint = point;
      });
      _mapController.move(point, 17);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Не удалось определить координаты. Включите геолокацию и разрешите её в настройках.',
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

  void _save() {
    final point = _selectedPoint;
    if (point == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Сначала выберите точку на карте')),
      );
      return;
    }

    Navigator.pop(
      context,
      HouseCoordinates(latitude: point.latitude, longitude: point.longitude),
    );
  }

  @override
  void initState() {
    super.initState();
    if (widget.initialLatitude != null && widget.initialLongitude != null) {
      _selectedPoint = LatLng(
        widget.initialLatitude!,
        widget.initialLongitude!,
      );
    }
  }

  Widget _currentButton(BuildContext context) {
    final onPressed = _isLoadingLocation ? null : _pickCurrentLocation;
    final icon = _isLoadingLocation
        ? const SizedBox.square(dimension: 24, child: LoadingIndicator())
        : const Icon(Icons.my_location);
    const label = Text('Текущая');
    if (!isIos) {
      return FloatingActionButton.extended(
        onPressed: onPressed,
        icon: icon,
        label: label,
      );
    }
    return GlassBackground(
      // Без подкраски белый текст тёмной темы теряется на светлой карте.
      tint: Theme.of(context).colorScheme.surface.withValues(alpha: 0.8),
      child: TextButton.icon(
        style: TextButton.styleFrom(
          minimumSize: const Size(44, 50),
          shape: const StadiumBorder(),
          // Плитки карты светлые и в тёмной теме: цвет берётся от стекла.
          foregroundColor: Theme.of(context).colorScheme.onSurface,
        ),
        onPressed: onPressed,
        icon: icon,
        label: label,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final attribution = RichAttributionWidget(
      popupBackgroundColor: Theme.of(context).colorScheme.surface,
      attributions: [TextSourceAttribution('OpenStreetMap contributors')],
    );
    return Scaffold(
      appBar: CustomAppBar(
        title: 'Геометка',
        leading: const AppBackButton(),
        actions: [
          IconButton(
            tooltip: 'Сохранить',
            onPressed: _save,
            icon: const Icon(Icons.check),
          ),
        ],
      ),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _initialCenter,
              initialZoom: 16,
              onTap: (_, point) {
                setState(() {
                  _selectedPoint = point;
                });
              },
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.timeserve.app',
              ),
              MarkerLayer(
                markers: [
                  if (_selectedPoint != null)
                    Marker(
                      point: _selectedPoint!,
                      width: 44,
                      height: 44,
                      child: Icon(
                        Icons.location_on,
                        size: 44,
                        color: Theme.of(context).colorScheme.mapPin,
                      ),
                    ),
                ],
              ),
              // flutter_map ещё на старом material: цвета темы до него не доходят.
              // На iOS выше полоски «Домой».
              isIos ? SafeArea(child: attribution) : attribution,
            ],
          ),
          if (_selectedPoint == null)
            Positioned(
              left: 16,
              right: 16,
              top: 16,
              child: IgnorePointer(
                child: Center(
                  child: Material(
                    color: Theme.of(context).colorScheme.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(8),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      child: Text('Нажмите на карту, чтобы поставить метку'),
                    ),
                  ),
                ),
              ),
            ),
          Positioned(
            right: 16,
            bottom: 96 + (isIos ? MediaQuery.paddingOf(context).bottom : 0),
            child: _currentButton(context),
          ),
        ],
      ),
    );
  }
}
