import 'package:material_ui/material_ui.dart';

import 'ios_glass.dart';
import 'unsaved_changes_guard.dart';

/// Крупная кнопка (56) для главного действия. Ширину задаёт родитель.
ButtonStyle get largeButtonStyle => ButtonStyle(
  sizeVariant: ButtonSizeVariant.medium,
  // Тема iOS задаёт 50, без этого она перебила бы размер.
  minimumSize: isIos ? const WidgetStatePropertyAll(Size(64, 56)) : null,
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
    // iOS: штатное смахивание закрывает лист мимо вопроса о несохранённом,
    // поэтому его жест ловит сам AppSheet; он же рисует ручку и стекло.
    enableDrag: !isIos,
    showDragHandle: !isIos,
    backgroundColor: isIos ? Colors.transparent : null,
    elevation: isIos ? 0 : null,
    barrierColor: isIos ? Colors.black.withValues(alpha: 0.3) : null,
    builder: builder,
  );
}

/// Рамка листа (на iOS вместе с ручкой и стеклом): заголовок с «Закрыть», прокручиваемое тело, низ.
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

  /// Только iOS: кнопка 44×44 в шапке справа.
  final Widget? iosAction;

  const AppSheet({
    super.key,
    this.iosAction,
    required this.title,
    required this.children,
    this.footer,
    this.isDirty,
    this.listenables = const [],
  });

  Widget _titleText(TextStyle? style, {TextAlign? align}) => Semantics(
    header: true,
    child: Text(
      title,
      style: style,
      textAlign: align,
      maxLines: 3,
      overflow: TextOverflow.ellipsis,
    ),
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
    final round = IconButton.styleFrom(
      fixedSize: const Size.square(44),
      foregroundColor: theme.colorScheme.onSurface,
      backgroundColor: theme.colorScheme.onSurface.withValues(alpha: 0.08),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Row(
        children: [
          _closeButton(context, style: round),
          Expanded(
            child: _titleText(
              theme.textTheme.titleMedium?.copyWith(
                fontSize: 17,
                letterSpacing: sfTracking(17),
                fontWeight: FontWeight.w600,
              ),
              align: TextAlign.center,
            ),
          ),
          // Без действия тоже занимает место: заголовок строго по центру.
          SizedBox.square(
            dimension: 44,
            child: iosAction == null
                ? null
                : IconButtonTheme(
                    data: IconButtonThemeData(style: round),
                    child: iosAction!,
                  ),
          ),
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
        if (ios)
          _DragArea(
            child: Column(
              children: [
                Container(
                  width: 36,
                  height: 5,
                  margin: const EdgeInsets.only(top: 6),
                  decoration: BoxDecoration(
                    // Нейтральный: outline из акцента выходит цветным.
                    color: Color(
                      theme.brightness == Brightness.dark
                          ? 0x4DEBEBF5
                          : 0x4D3C3C43,
                    ),
                    borderRadius: BorderRadius.circular(2.5),
                  ),
                ),
                _iosHeader(context),
              ],
            ),
          )
        else
          _header(context),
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
    if (ios) sheet = Theme(data: _iosSheetTheme(theme), child: sheet);
    sheet = ios
        ? Padding(
            padding: EdgeInsets.fromLTRB(8, 0, 8, 8 + keyboard),
            child: GlassBackground(
              radius: 38,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(38),
                // Серый слоем поверх стекла: tint самого стекла даёт сиреневый.
                child: ColoredBox(
                  color:
                      (theme.brightness == Brightness.dark
                              ? const Color(0xFF1C1C1E)
                              : theme.scaffoldBackgroundColor)
                          .withValues(alpha: 0.85),
                  child: sheet,
                ),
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

/// В листе iOS невыбранные чипы серые, поля — «вложенного» цвета; в тёмной
/// теме карточки светлее страничных, иначе сливаются с листом.
ThemeData _iosSheetTheme(ThemeData theme) {
  final chips = theme.chipTheme;
  var colors = theme.colorScheme;
  if (theme.brightness == Brightness.dark) {
    final card = colors.surfaceContainerHigh;
    colors = colors.copyWith(
      surfaceContainerLowest: card,
      surfaceContainerLow: card,
      surfaceContainer: card,
    );
  }
  return theme.copyWith(
    colorScheme: colors,
    chipTheme: chips.copyWith(
      color: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? chips.color?.resolve(states)
            // Непрозрачный: чип подкладывает под цвет свою белую подложку.
            : Color(
                theme.brightness == Brightness.dark ? 0xFF3A3A3C : 0xFFE1E1E6,
              ),
      ),
    ),
    inputDecorationTheme: theme.inputDecorationTheme.copyWith(
      fillColor: theme.colorScheme.surfaceContainerHigh,
    ),
  );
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
