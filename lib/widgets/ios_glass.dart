import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

/// Нативное «стекло» (ios/Runner/GlassViews.swift) есть только на iOS.
bool get isIos => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

/// Серая заливка iOS: чипы в листах, поиск, тихие кнопки.
Color iosGrey(Brightness brightness) =>
    Color(brightness == Brightness.dark ? 0x42767680 : 0x1F767680);

/// Акцент для текста на [iosGrey]: сам акцент там не дотягивает до 4.5:1.
Color iosSoftTint(ColorScheme colors) =>
    Color.lerp(colors.primary, colors.onSurface, 0.15)!;

/// `style:` для FilledButton.tonal: на iOS серая с акцентным текстом (вариант
/// кнопки тема не различает), на Android null.
ButtonStyle? tonalStyle(BuildContext context) {
  if (!isIos) return null;
  final colors = Theme.of(context).colorScheme;
  return FilledButton.styleFrom(
    backgroundColor: iosGrey(colors.brightness),
    foregroundColor: iosSoftTint(colors),
  );
}

/// Разрядка SF по кеглю (таблица Apple).
double sfTracking(double size) => switch (size) {
  <= 11 => 0.06,
  <= 12 => 0,
  <= 13 => -0.08,
  <= 14 => -0.15,
  <= 15 => -0.23,
  <= 16 => -0.31,
  <= 17 => -0.43,
  <= 20 => -0.45,
  <= 22 => -0.26,
  <= 24 => 0.07,
  <= 28 => 0.38,
  <= 34 => 0.4,
  _ => 0.37,
};

/// Прозрачный запас над капсулой панели вкладок.
const glassTabBarHeadroom = 10.0;

/// Высота панели: капсула, запас сверху и нижний отступ системы.
double glassTabBarHeight(BuildContext context) =>
    76 + MediaQuery.viewPaddingOf(context).bottom;

/// Сколько прокручиваемому на вкладке оставить снизу под панель. Только iOS:
/// на Android место забирает сама панель.
double tabBarInset(BuildContext context) =>
    isIos ? MediaQuery.paddingOf(context).bottom : 0;

/// Системная панель вкладок. Подписи и значки задаёт нативная часть.
class GlassTabBar extends StatefulWidget {
  final int currentIndex;
  final ValueChanged<int> onSelected;

  const GlassTabBar({
    super.key,
    required this.currentIndex,
    required this.onSelected,
  });

  @override
  State<GlassTabBar> createState() => _GlassTabBarState();
}

class _GlassTabBarState extends State<GlassTabBar> {
  MethodChannel? _channel;
  late bool _dark;
  late int _tint;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final tint = theme.colorScheme.primary.toARGB32();
    if (_channel != null) {
      if (dark != _dark) _channel!.invokeMethod<void>('brightness', dark);
      if (tint != _tint) _channel!.invokeMethod<void>('tint', tint);
    }
    _dark = dark;
    _tint = tint;
  }

  @override
  void didUpdateWidget(GlassTabBar old) {
    super.didUpdateWidget(old);
    if (old.currentIndex != widget.currentIndex) {
      _channel?.invokeMethod<void>('select', widget.currentIndex);
    }
  }

  @override
  void dispose() {
    _channel?.setMethodCallHandler(null);
    super.dispose();
  }

  void _onCreated(int id) {
    if (!mounted) return;
    _channel = MethodChannel('timeserve/glass_tab_bar/$id')
      ..setMethodCallHandler((call) async {
        if (call.method == 'selected') {
          widget.onSelected(call.arguments as int);
        }
      });
    // Пока вид создавался, вкладка или тема могли смениться.
    _channel!.invokeMethod<void>('select', widget.currentIndex);
    _channel!.invokeMethod<void>('brightness', _dark);
    _channel!.invokeMethod<void>('tint', _tint);
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: glassTabBarHeight(context),
      child: UiKitView(
        viewType: 'timeserve/glass_tab_bar',
        creationParams: {
          'index': widget.currentIndex,
          'dark': _dark,
          'tint': _tint,
        },
        creationParamsCodec: const StandardMessageCodec(),
        onPlatformViewCreated: _onCreated,
      ),
    );
  }
}

/// Стеклянная подложка под [child]; нажатия достаются Flutter.
class GlassBackground extends StatelessWidget {
  final Widget child;

  /// null — капсула.
  final double? radius;
  final Color? tint;

  const GlassBackground({
    super.key,
    required this.child,
    this.radius,
    this.tint,
  });

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final argb = tint?.toARGB32();
    return Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: UiKitView(
              // Вид не обновляется на месте: при смене темы создаём заново.
              key: ValueKey((dark, argb, radius)),
              viewType: 'timeserve/glass',
              hitTestBehavior: PlatformViewHitTestBehavior.transparent,
              creationParams: {'dark': dark, 'tint': argb, 'radius': radius},
              creationParamsCodec: const StandardMessageCodec(),
            ),
          ),
        ),
        child,
      ],
    );
  }
}
