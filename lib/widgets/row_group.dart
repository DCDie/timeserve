import 'package:material_ui/material_ui.dart';

import 'ios_glass.dart';

/// Сегментированный список Material 3: зазор 2, скругление 16 снаружи и 4
/// внутри. На iOS одна карточка 26 с волосяными разделителями.
class RowGroup extends StatelessWidget {
  final List<Widget> children;

  /// [EdgeInsets.zero], если поля уже дал родитель.
  final EdgeInsets padding;

  const RowGroup({
    super.key,
    required this.children,
    this.padding = const EdgeInsets.symmetric(horizontal: 16),
  });

  @override
  Widget build(BuildContext context) {
    const outer = Radius.circular(16);
    const inner = Radius.circular(4);
    if (isIos) {
      return Padding(
        padding: padding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < children.length; i++)
              RowCard(
                isFirst: i == 0,
                isLast: i == children.length - 1,
                padding: EdgeInsets.zero,
                child: children[i],
              ),
          ],
        ),
      );
    }
    return Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 2,
        children: [
          for (var i = 0; i < children.length; i++)
            Material(
              color: Theme.of(context).colorScheme.surfaceContainer,
              clipBehavior: Clip.antiAlias,
              borderRadius: BorderRadius.vertical(
                top: i == 0 ? outer : inner,
                bottom: i == children.length - 1 ? outer : inner,
              ),
              // Иначе экранный диктор сливает строку с соседями в одну кнопку.
              child: Semantics(container: true, child: children[i]),
            ),
        ],
      ),
    );
  }
}

/// Строка ленивого списка (builder/SliverList), на iOS выглядящая частью одной
/// карточки; на Android — сам [child]. Разделители списка на iOS не нужны.
class RowCard extends StatelessWidget {
  final bool isFirst;
  final bool isLast;
  final EdgeInsets padding;
  final Widget child;

  const RowCard({
    super.key,
    required this.isFirst,
    required this.isLast,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 16),
  });

  @override
  Widget build(BuildContext context) {
    if (!isIos) return child;
    const radius = Radius.circular(26);
    return Padding(
      padding: padding,
      child: Material(
        color: Theme.of(context).colorScheme.surfaceContainer,
        clipBehavior: Clip.antiAlias,
        borderRadius: BorderRadius.vertical(
          top: isFirst ? radius : Radius.zero,
          bottom: isLast ? radius : Radius.zero,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Иначе экранный диктор сливает строку с соседями в одну кнопку.
            Semantics(container: true, child: child),
            if (!isLast) const Divider(height: 0.5, indent: 16),
          ],
        ),
      ),
    );
  }
}

/// Белая карточка iOS под свободное содержимое (итоги, календарь); на Android —
/// сам [child], без полей и фона.
class IosCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets margin;
  final EdgeInsets padding;

  const IosCard({
    super.key,
    required this.child,
    this.margin = const EdgeInsets.symmetric(horizontal: 16),
    this.padding = EdgeInsets.zero,
  });

  @override
  Widget build(BuildContext context) {
    if (!isIos) return child;
    return Padding(
      padding: margin,
      child: Material(
        color: Theme.of(context).colorScheme.surfaceContainer,
        clipBehavior: Clip.antiAlias,
        borderRadius: BorderRadius.circular(26),
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}
