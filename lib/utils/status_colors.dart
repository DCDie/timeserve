import 'package:material_ui/material_ui.dart';

/// Цвета статусов, читаемые в светлой и тёмной теме (контраст текста на
/// своём фоне не ниже 4.5:1).
extension StatusColors on ColorScheme {
  bool get _dark => brightness == Brightness.dark;

  Color get successText => Color(_dark ? 0xFFC8E6C9 : 0xFF1B5E20);

  /// Второстепенный текст вместо Colors.grey.
  Color get mutedText => onSurfaceVariant;

  /// Метки на карте: плитки светлые и в тёмной теме.
  Color get mapPin => brightness == Brightness.dark ? errorContainer : error;
}
