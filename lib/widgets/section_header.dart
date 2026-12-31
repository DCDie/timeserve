import 'package:material_ui/material_ui.dart';

/// Заголовок раздела с необязательным действием справа. Отступы свои.
class SectionHeader extends StatelessWidget {
  final String title;
  final Widget? action;

  const SectionHeader(this.title, {super.key, this.action});

  @override
  Widget build(BuildContext context) {
    return Padding(
      // С действием справа 4: у кнопок есть собственное поле.
      padding: EdgeInsets.fromLTRB(16, 16, action == null ? 16 : 4, 0),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ),
            ?action,
          ],
        ),
      ),
    );
  }
}
