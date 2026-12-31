import 'package:material_ui/material_ui.dart';

/// Сообщение на 5 секунд с «Отменить». [messenger] берут до await и до
/// закрытия экрана.
void showUndoSnackBar(
  ScaffoldMessengerState messenger,
  String text,
  VoidCallback onUndo,
) {
  messenger
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        content: Text(text),
        duration: const Duration(seconds: 5),
        // Без этого Flutter держит сообщение с кнопкой, пока не нажмут.
        persist: false,
        action: SnackBarAction(label: 'Отменить', onPressed: onUndo),
      ),
    );
}
