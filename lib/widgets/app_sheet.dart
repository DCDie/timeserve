import 'package:material_ui/material_ui.dart';

import 'unsaved_changes_guard.dart';

/// Крупная кнопка (56) для главного действия. Ширину задаёт родитель.
const largeButtonStyle = ButtonStyle(sizeVariant: ButtonSizeVariant.medium);

/// Открывает лист; [builder] возвращает [AppSheet] или виджет, который его строит.
Future<T?> showAppSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: builder,
  );
}

/// Рамка листа (ручку рисует сам лист): заголовок с «Закрыть», прокручиваемое тело, низ.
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
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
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
