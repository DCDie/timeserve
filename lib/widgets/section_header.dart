import 'package:material_ui/material_ui.dart';

import 'ios_glass.dart';

/// Заголовок раздела с необязательным действием справа. Отступы свои.
class SectionHeader extends StatelessWidget {
  final String title;
  final Widget? action;

  const SectionHeader(this.title, {super.key, this.action});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    var style = theme.textTheme.titleMedium;
    // iOS: заголовок крупнее и вровень с текстом внутри карточек под ним.
    if (isIos) {
      style = style?.copyWith(
        fontSize: 17,
        letterSpacing: sfTracking(17),
        fontWeight: FontWeight.w600,
        color: theme.colorScheme.onSurface,
      );
    }
    return Padding(
      // С действием справа 4: у кнопок есть собственное поле.
      padding: EdgeInsets.fromLTRB(
        isIos ? 32 : 16,
        16,
        action == null || isIos ? 16 : 4,
        0,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          children: [
            Expanded(
              child: Semantics(header: true, child: Text(title, style: style)),
            ),
            ?action,
          ],
        ),
      ),
    );
  }
}
