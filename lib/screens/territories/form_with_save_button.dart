import 'package:material_ui/material_ui.dart';

import '../../widgets/app_sheet.dart';

/// Форма с большой «Сохранить» под прокруткой; клавиатура её не закрывает.
class FormWithSaveButton extends StatelessWidget {
  final Widget child;
  final VoidCallback? onSave;

  const FormWithSaveButton({
    super.key,
    required this.child,
    required this.onSave,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(child: child),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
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
      ],
    );
  }
}
