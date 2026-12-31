import 'package:material_ui/material_ui.dart';

import 'ios_glass.dart';

/// Поле поиска с кнопкой очистки. Отступы по краям задаёт экран.
class AppSearchField extends StatelessWidget {
  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  const AppSearchField({
    super.key,
    required this.controller,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    OutlineInputBorder border([BorderSide side = BorderSide.none]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(28),
          borderSide: side,
        );
    return ValueListenableBuilder(
      valueListenable: controller,
      builder: (context, value, _) => TextField(
        controller: controller,
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: 'Поиск',
          filled: true,
          fillColor: isIos
              ? iosGrey(colors.brightness)
              : colors.surfaceContainerHigh,
          contentPadding: const EdgeInsets.symmetric(vertical: 16),
          border: border(),
          enabledBorder: border(),
          focusedBorder: border(BorderSide(color: colors.primary, width: 2)),
          prefixIcon: const Icon(Icons.search),
          suffixIcon: value.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Очистить',
                  icon: const Icon(Icons.close),
                  onPressed: () {
                    controller.clear();
                    onChanged('');
                  },
                ),
        ),
      ),
    );
  }
}
