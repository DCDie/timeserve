import 'package:material_ui/material_ui.dart';

/// Цвета статусов, читаемые в светлой и тёмной теме (контраст текста на
/// своём фоне не ниже 4.5:1).
extension StatusColors on ColorScheme {
  bool get _dark => brightness == Brightness.dark;

  Color get infoText => Color(_dark ? 0xFFB3E5FC : 0xFF01579B);
  Color get infoBackground => Color(_dark ? 0xFF0D3A56 : 0xFFE1F5FE);

  Color get successText => Color(_dark ? 0xFFC8E6C9 : 0xFF1B5E20);
  Color get successBackground => Color(_dark ? 0xFF1E3D22 : 0xFFE8F5E9);

  Color get warningText => Color(_dark ? 0xFFFFE0B2 : 0xFF8A3B00);
  Color get warningBackground => Color(_dark ? 0xFF4A2E0A : 0xFFFFF3E0);

  /// Второстепенный текст вместо Colors.grey.
  Color get mutedText => onSurfaceVariant;

  /// Заливка полей и карточек вместо Colors.white.
  Color get fieldFill => _dark ? surfaceContainer : Colors.white;
}
