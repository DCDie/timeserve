import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Предложение новой версии. Только Android: App Store самообновление запрещает,
/// поэтому сеть и установка целиком в Updater.kt.
class UpdateBar extends StatefulWidget {
  const UpdateBar({super.key});

  static const channel = MethodChannel('timeserve/updater');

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
    _check();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _check();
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
        color: colors.secondaryContainer,
        child: SafeArea(
          top: false,
          bottom: false,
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
                            style: TextStyle(color: colors.onSecondaryContainer),
                          ),
                          FilledButton(
                            onPressed: _downloading ? null : _update,
                            child: const Text('Обновить'),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Позже',
                      color: colors.onSecondaryContainer,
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
