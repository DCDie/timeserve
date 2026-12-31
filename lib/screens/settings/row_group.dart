import 'package:material_ui/material_ui.dart';

/// Сегментированный список Material 3: зазор 2, скругление 16 снаружи и 4
/// внутри.
class RowGroup extends StatelessWidget {
  final List<Widget> children;

  const RowGroup({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    const outer = Radius.circular(16);
    const inner = Radius.circular(4);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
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
              child: children[i],
            ),
        ],
      ),
    );
  }
}
