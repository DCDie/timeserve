import 'package:flutter/material.dart';

import 'ios_glass.dart';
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
    // На iOS панель рисует сам AppSheet.
    backgroundColor: isIos ? Colors.transparent : null,
    elevation: isIos ? 0 : null,
    barrierColor: isIos ? Colors.black.withValues(alpha: 0.3) : null,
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

  Widget _titleText(TextStyle? style, {TextAlign? align}) => Semantics(
    header: true,
    child: Text(title, style: style, textAlign: align),
  );

  Widget _closeButton(BuildContext context, {ButtonStyle? style}) => IconButton(
    tooltip: 'Закрыть',
    style: style,
    icon: const Icon(Icons.close),
    onPressed: () => Navigator.maybePop(context),
  );

  Widget _header(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 56),
    child: Padding(
      padding: const EdgeInsets.only(left: 16, right: 8),
      child: Row(
        children: [
          Expanded(child: _titleText(Theme.of(context).textTheme.titleLarge)),
          _closeButton(context),
        ],
      ),
    ),
  );

  Widget _iosHeader(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Row(
        children: [
          _closeButton(
            context,
            style: IconButton.styleFrom(
              fixedSize: const Size.square(44),
              foregroundColor: theme.colorScheme.onSurface,
              backgroundColor: theme.colorScheme.onSurface.withValues(
                alpha: 0.08,
              ),
            ),
          ),
          Expanded(
            child: _titleText(
              theme.textTheme.titleMedium?.copyWith(
                fontSize: 17,
                fontWeight: FontWeight.w600,
              ),
              align: TextAlign.center,
            ),
          ),
          // Уравновешивает кнопку слева: заголовок строго по центру.
          const SizedBox(width: 44),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ios = isIos;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    Widget sheet = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _DragArea(
          child: Column(
            children: [
              Container(
                width: ios ? 36 : 32,
                height: ios ? 5 : 4,
                margin: EdgeInsets.only(top: ios ? 6 : 12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.outline,
                  borderRadius: BorderRadius.circular(ios ? 2.5 : 2),
                ),
              ),
              ios ? _iosHeader(context) : _header(context),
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
              data: FilledButtonThemeData(
                // Цвета и форму темы iOS локальная тема иначе затрёт.
                style: ios
                    ? largeButtonStyle.merge(theme.filledButtonTheme.style)
                    : largeButtonStyle,
              ),
              child: footer!,
            ),
          ),
      ],
    );
    sheet = ios
        ? Padding(
            padding: EdgeInsets.fromLTRB(8, 0, 8, 8 + keyboard),
            child: GlassBackground(
              radius: 38,
              tint: theme.colorScheme.surface.withValues(alpha: 0.65),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(38),
                child: sheet,
              ),
            ),
          )
        : Padding(
            padding: EdgeInsets.only(bottom: keyboard),
            child: SafeArea(top: false, child: sheet),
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
