import 'package:material_ui/material_ui.dart';

import 'unsaved_changes_guard.dart';

/// Крупная кнопка (56) для главного действия. Ширину задаёт родитель.
final ButtonStyle largeButtonStyle = FilledButton.styleFrom(
  minimumSize: const Size(64, 56),
  textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
);

/// Открывает лист; [builder] возвращает [AppSheet] или виджет, который его строит.
Future<T?> showAppSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    // Штатное смахивание закрывает лист мимо вопроса о несохранённом,
    // поэтому его жест ловит сам AppSheet.
    enableDrag: false,
    showDragHandle: false,
    builder: builder,
  );
}

/// Рамка листа: ручка, заголовок с «Закрыть», прокручиваемое тело, низ.
/// Ширину на планшетах (640) ограничивает сам Material 3.
class AppSheet extends StatelessWidget {
  final String title;
  final List<Widget> children;

  /// Прижат к низу; [FilledButton] внутри получает высоту 56 и всю ширину.
  final Widget? footer;

  /// Если задан, выход с несохранённым переспрашивает.
  final bool Function()? isDirty;

  /// От чего [isDirty] меняется без перестроения листа (контроллеры полей).
  final List<Listenable> listenables;

  const AppSheet({
    super.key,
    required this.title,
    required this.children,
    this.footer,
    this.isDirty,
    this.listenables = const [],
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sheet = Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _DragArea(
              child: Column(
                children: [
                  Container(
                    width: 32,
                    height: 4,
                    margin: const EdgeInsets.only(top: 12),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.outline,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 56),
                    child: Padding(
                      padding: const EdgeInsets.only(left: 16, right: 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: Semantics(
                              header: true,
                              child: Text(
                                title,
                                style: theme.textTheme.titleLarge,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Закрыть',
                            icon: const Icon(Icons.close),
                            onPressed: () => Navigator.maybePop(context),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                // Сверху 8: иначе подпись первого поля обрезается.
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: children,
                ),
              ),
            ),
            if (footer != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: FilledButtonTheme(
                  data: FilledButtonThemeData(style: largeButtonStyle),
                  child: footer!,
                ),
              ),
          ],
        ),
      ),
    );
    if (isDirty == null) return sheet;
    return UnsavedChangesGuard(
      listenables: listenables,
      isDirty: isDirty!,
      child: sheet,
    );
  }
}

/// Смахивание вниз за шапку — то же, что «назад».
class _DragArea extends StatefulWidget {
  final Widget child;

  const _DragArea({required this.child});

  @override
  State<_DragArea> createState() => _DragAreaState();
}

class _DragAreaState extends State<_DragArea> {
  double _dragged = 0;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onVerticalDragStart: (_) => _dragged = 0,
      onVerticalDragUpdate: (d) => _dragged += d.delta.dy,
      onVerticalDragEnd: (d) {
        if (_dragged > 56 || (d.primaryVelocity ?? 0) > 700) {
          Navigator.maybePop(context);
        }
      },
      child: widget.child,
    );
  }
}
