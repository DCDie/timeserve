import 'package:material_ui/material_ui.dart';

import '../widgets/ios_glass.dart';

/// Цвет приложения на выбор. В настройках хранится [Enum.name].
enum AppAccent {
  blue('Синий', 0xFF2196F3, 0xFF0068D6, 0xFF4AA3FF, 0xFF0A6FE0),
  cyan('Голубой', 0xFF00ACC1, 0xFF00739C, 0xFF4DD2F5, 0xFF007A9A),
  teal('Бирюзовый', 0xFF00A87C, 0xFF00795F, 0xFF2FDBBC, 0xFF007D69),
  green('Зелёный', 0xFF4CAF50, 0xFF2B7A1F, 0xFF5FD45A, 0xFF2E7D32),
  orange('Оранжевый', 0xFFFF9800, 0xFFA84F00, 0xFFFF9F40, 0xFFB45309),
  pink('Розовый', 0xFFE91E63, 0xFFC2185B, 0xFFFF6F9F, 0xFFC92765),
  purple('Фиолетовый', 0xFF9C27B0, 0xFF8039C6, 0xFFC190FF, 0xFF8547C9),
  gray('Серый', 0xFF808080, 0xFF5F6065, 0xFFB4B4BA, 0xFF66666C);

  const AppAccent(
    this.label,
    this._seed,
    this._iosLight,
    this._iosDark,
    this._iosDarkFill,
  );

  final String label;
  final int _seed, _iosLight, _iosDark, _iosDarkFill;

  Color get seed => Color(_seed);

  /// Заливка кнопок iOS в тёмной теме: белый на ярком акценте не читается.
  Color get iosDarkFill => Color(_iosDarkFill);

  static AppAccent fromName(String? name) => values.asNameMap()[name] ?? blue;

  /// Схема Material с акцентом текущей платформы.
  ColorScheme scheme(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    var scheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: brightness,
      // tonalSpot придаёт серому цветной оттенок.
      dynamicSchemeVariant: this == gray
          ? DynamicSchemeVariant.monochrome
          : DynamicSchemeVariant.tonalSpot,
    );
    if (this == gray) {
      // Штатный monochrome даёт чёрный или белый акцент, а не серый.
      scheme = scheme.copyWith(
        primary: Color(dark ? 0xFFC6C6C6 : 0xFF5E5E5E),
        onPrimary: Color(dark ? 0xFF303030 : 0xFFFFFFFF),
        primaryContainer: Color(dark ? 0xFF474747 : 0xFFE2E2E2),
        onPrimaryContainer: Color(dark ? 0xFFE2E2E2 : 0xFF1B1B1B),
      );
    }
    if (!isIos) {
      if (this == blue || this == gray) return scheme;
      // У tonalSpot приглушённые голубой, бирюзовый и зелёный почти не
      // различить, поэтому акцент берём насыщенный.
      final vivid = ColorScheme.fromSeed(
        seedColor: seed,
        brightness: brightness,
        dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
      );
      return scheme.copyWith(
        primary: vivid.primary,
        onPrimary: vivid.onPrimary,
      );
    }
    return scheme.copyWith(
      primary: Color(dark ? _iosDark : _iosLight),
      onPrimary: dark ? Colors.black : Colors.white,
    );
  }
}
