import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../providers/settings_provider.dart';
import '../../utils/app_accent.dart';
import '../../widgets/row_group.dart';
import '../../widgets/section_header.dart';

/// Выбор цвета приложения; применяется сразу.
class AccentSection extends StatelessWidget {
  const AccentSection({super.key});

  @override
  Widget build(BuildContext context) {
    final current = context.select<SettingsProvider, AppAccent>(
      (p) => p.accent,
    );
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader('Цвет'),
        RowGroup(
          children: [
            Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                children: [
                  LayoutBuilder(
                    builder: (context, box) {
                      // Все восемь в ряд только там, где им просторно, иначе по 4.
                      final width = box.maxWidth / (box.maxWidth < 560 ? 4 : 8);
                      return Wrap(
                        children: [
                          for (final accent in AppAccent.values)
                            SizedBox(
                              width: width.floorToDouble(),
                              height: 56,
                              child: _Swatch(
                                accent,
                                key: ValueKey(accent),
                                selected: accent == current,
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text(
                      current.label,
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _Swatch extends StatelessWidget {
  final AppAccent accent;
  final bool selected;

  const _Swatch(this.accent, {super.key, required this.selected});

  @override
  Widget build(BuildContext context) {
    final colors = accent.scheme(Theme.of(context).brightness);
    void select() => context.read<SettingsProvider>().updateAccent(accent);
    return Semantics(
      container: true,
      button: true,
      inMutuallyExclusiveGroup: true,
      checked: selected,
      selected: selected,
      label: accent.label,
      onTap: select,
      excludeSemantics: true,
      child: InkResponse(
        onTap: select,
        radius: 28,
        child: Center(
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: colors.primary,
              shape: BoxShape.circle,
            ),
            child: selected ? Icon(Icons.check, color: colors.onPrimary) : null,
          ),
        ),
      ),
    );
  }
}
