import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'ios_glass.dart';
import 'package:flutter/services.dart';

/// Предложение новой версии. Только Android: App Store самообновление запрещает,
/// поэтому сеть и установка целиком в Updater.kt.
class UpdateBar extends StatefulWidget {
  const UpdateBar({super.key});

  static const channel = MethodChannel('timeserve/updater');

  static final _found = ValueNotifier<String?>(null);

  /// Проверка по кнопке, только Android. true — есть новая версия (панель
  /// покажет её, даже после «Позже»), false — нет, null — проверить не вышло.
  static Future<bool?> checkNow() async {
    try {
      final version = await channel.invokeMethod<String>('check', true);
      if (version == null) return false;
      // Сначала null: иначе повторно найденная версия не известит панель.
      _found.value = null;
      _found.value = version;
      return true;
    } catch (e) {
      debugPrint('Update check failed: $e');
      return null;
    }
  }

  @override
  State<UpdateBar> createState() => _UpdateBarState();
}

class _UpdateBarState extends State<UpdateBar> with WidgetsBindingObserver {
  String? _version;
  bool _downloading = false;
  bool _dismissed = false;

  bool get _android => defaultTargetPlatform == TargetPlatform.android;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    UpdateBar._found.addListener(_onFound);
    _check();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    UpdateBar._found.removeListener(_onFound);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _check();
  }

  void _onFound() {
    final version = UpdateBar._found.value;
    if (version == null) return;
    setState(() {
      _version = version;
      _dismissed = false;
    });
  }

  Future<T?> _invoke<T>(String method) async {
    try {
      return await UpdateBar.channel.invokeMethod<T>(method);
    } on PlatformException {
      return null; // об ошибке уже сказал Toast из Updater.kt
    } on MissingPluginException {
      return null; // виджет-тесты
    }
  }

  Future<void> _check() async {
    if (!_android || _dismissed) return;
    final version = await _invoke<String>('check');
    // null — это и «нет сети»: уже найденную версию не прячем.
    if (version != null && mounted) setState(() => _version = version);
  }

  Future<void> _update() async {
    setState(() => _downloading = true);
    await _invoke<bool>('update');
    if (mounted) setState(() => _downloading = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_version == null || _dismissed) return const SizedBox.shrink();
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      container: true,
      liveRegion: true,
      child: Material(
        color: colors.surfaceContainerHigh,
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_downloading) const LinearProgressIndicator(),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        children: [
                          Text(
                            _downloading
                                ? 'Скачиваю обновление…'
                                : 'Доступна версия $_version',
                            style: TextStyle(color: colors.onSurface),
                          ),
                          FilledButton.tonal(
                            style: tonalStyle(context),
                            onPressed: _downloading ? null : _update,
                            child: const Text('Обновить'),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Позже',
                      color: colors.onSurfaceVariant,
                      icon: const Icon(Icons.close),
                      onPressed: () => setState(() => _dismissed = true),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
