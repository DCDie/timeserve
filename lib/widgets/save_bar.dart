import 'package:material_ui/material_ui.dart';

import 'app_sheet.dart';

/// Большая «Сохранить» для Scaffold.bottomNavigationBar, не для body: тогда
/// сообщение снизу не закрывает кнопку.
class SaveBar extends StatelessWidget {
  final VoidCallback? onSave;

  const SaveBar({super.key, required this.onSave});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          8,
          16,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        // Та же ширина, что у ContentWidth, но без растяжения по высоте.
        child: Align(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: largeButtonStyle,
                onPressed: onSave,
                child: const Text('Сохранить'),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
