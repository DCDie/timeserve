import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'ios_glass.dart';

/// Главное действие экрана: на Android это [fab], на iOS кнопка справа в
/// шапке (`CustomAppBar(primaryAction:)`).
class PrimaryAction {
  final IconData icon;
  final String label;
  final String? tooltip;
  final VoidCallback onPressed;

  /// iOS: капсула со значком и подписью вместо круга.
  final bool showLabel;

  const PrimaryAction({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.tooltip,
    this.showLabel = false,
  });

  /// `floatingActionButton: action.fab` — на iOS null.
  Widget? get fab => isIos
      ? null
      : FloatingActionButton.extended(
          onPressed: onPressed,
          tooltip: tooltip,
          icon: Icon(icon),
          label: Text(label),
        );
}

/// «Назад»: на iOS шеврон. [onPressed] по умолчанию maybePop.
class AppBackButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final String? tooltip;

  const AppBackButton({super.key, this.onPressed, this.tooltip = 'Назад'});

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip,
    icon: isIos
        ? const Icon(Icons.arrow_back_ios_new, size: 20)
        : const Icon(Icons.arrow_back),
    onPressed: onPressed ?? () => Navigator.maybePop(context),
  );
}

/// Крупный заголовок iOS первым прокручиваемым элементом (на Android пусто).
/// Сам даёт отступ под шапку; нужны `extendBodyBehindAppBar: isIos` у Scaffold
/// и `CustomAppBar(largeTitle: true)`.
class LargeTitle extends StatelessWidget {
  final String title;

  /// false — в шапке нет кнопок: заголовок встаёт сразу под строкой состояния.
  final bool toolbar;

  const LargeTitle(this.title, {super.key, this.toolbar = true});

  @override
  Widget build(BuildContext context) {
    if (!isIos) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        // Scaffold кладёт сюда вырез вместе с шапкой, viewPadding обнуляет.
        MediaQuery.paddingOf(context).top - (toolbar ? 0 : _height - 4),
        16,
        8,
      ),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Semantics(
          header: true,
          child: Text(
            title,
            // Крупнее «Посещения» рвётся посреди слова на узком экране.
            textScaler: MediaQuery.textScalerOf(
              context,
            ).clamp(maxScaleFactor: 1.7),
            style: Theme.of(context).textTheme.headlineLarge?.copyWith(
              fontSize: 34,
              height: 41 / 34,
              fontWeight: FontWeight.w700,
              letterSpacing: sfTracking(34),
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}

const _height = 64.0;

class CustomAppBar extends StatefulWidget implements PreferredSizeWidget {
  final String title;
  final List<Widget>? actions;
  final Widget? leading;

  /// Только iOS; на Android действие берут из [PrimaryAction.fab].
  final PrimaryAction? primaryAction;

  /// iOS: заголовок шапки виден лишь после того, как уехал [LargeTitle].
  final bool largeTitle;

  const CustomAppBar({
    super.key,
    required this.title,
    this.actions,
    this.leading,
    this.primaryAction,
    this.largeTitle = false,
  });

  @override
  State<CustomAppBar> createState() => _CustomAppBarState();

  @override
  Size get preferredSize => const Size.fromHeight(_height);
}

class _CustomAppBarState extends State<CustomAppBar> {
  ScrollNotificationObserverState? _observer;
  bool _scrolled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _observer?.removeListener(_onScroll);
    _observer = isIos && widget.largeTitle
        ? ScrollNotificationObserver.maybeOf(context)
        : null;
    _observer?.addListener(_onScroll);
  }

  @override
  void dispose() {
    _observer?.removeListener(_onScroll);
    super.dispose();
  }

  void _onScroll(ScrollNotification n) {
    if (n.depth != 0 || n.metrics.axis != Axis.vertical) return;
    // Высота строки крупного заголовка.
    final scrolled =
        n.metrics.extentBefore > MediaQuery.textScalerOf(context).scale(34);
    if (scrolled != _scrolled) setState(() => _scrolled = scrolled);
  }

  Widget _primary(BuildContext context, PrimaryAction action) {
    final theme = Theme.of(context);
    final filled = theme.filledButtonTheme.style;
    final fill =
        filled?.backgroundColor?.resolve({}) ?? theme.colorScheme.primary;
    final onFill =
        filled?.foregroundColor?.resolve({}) ?? theme.colorScheme.onPrimary;
    Widget button = action.showLabel
        ? TextButton.icon(
            style: TextButton.styleFrom(
              foregroundColor: onFill,
              minimumSize: const Size(44, 44),
              shape: const StadiumBorder(),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              textStyle: theme.textTheme.titleMedium?.copyWith(
                fontSize: 17,
                letterSpacing: sfTracking(17),
                fontWeight: FontWeight.w600,
              ),
            ),
            onPressed: action.onPressed,
            icon: Icon(action.icon),
            label: Text(action.label),
          )
        : IconButton(
            tooltip: action.tooltip ?? action.label,
            style: IconButton.styleFrom(
              foregroundColor: onFill,
              fixedSize: const Size.square(44),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            icon: Icon(action.icon),
            onPressed: action.onPressed,
          );
    if (action.showLabel && action.tooltip != null) {
      button = Tooltip(message: action.tooltip, child: button);
    }
    return GlassBackground(
      tint: fill.withValues(alpha: 0.9),
      child: SizedBox(height: 44, child: button),
    );
  }

  @override
  Widget build(BuildContext context) {
    final titleWidget = Text(widget.title, overflow: TextOverflow.ellipsis);
    if (!isIos) {
      return AppBar(
        title: titleWidget,
        leading: widget.leading,
        actions: widget.actions,
      );
    }

    final back =
        widget.leading ??
        ((ModalRoute.of(context)?.impliesAppBarDismissal ?? false)
            ? AppBackButton(
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
              )
            : null);
    final theme = Theme.of(context);
    final actions = widget.actions ?? const <Widget>[];
    final primary = widget.primaryAction;
    final page = theme.scaffoldBackgroundColor;
    // Без этого кнопка 48×48 по нажатию растягивает круг стекла в овал.
    final round = IconButtonThemeData(
      variant: theme.iconButtonTheme.variant,
      style: IconButton.styleFrom(
        fixedSize: const Size.square(44),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    );
    return AppBar(
      title: widget.largeTitle
          ? AnimatedOpacity(
              opacity: _scrolled ? 1 : 0,
              duration: const Duration(milliseconds: 200),
              child: titleWidget,
            )
          : titleWidget,
      centerTitle: true,
      titleTextStyle: theme.textTheme.titleMedium?.copyWith(
        fontSize: 17,
        letterSpacing: sfTracking(17),
        fontWeight: FontWeight.w600,
        color: theme.colorScheme.onSurface,
      ),
      backgroundColor: Colors.transparent,
      // Мягкий край: текст под строкой состояния остаётся читаемым.
      flexibleSpace: widget.largeTitle
          ? IgnorePointer(
              child: AnimatedOpacity(
                opacity: _scrolled ? 1 : 0,
                duration: const Duration(milliseconds: 200),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      // До низа строки заголовка фон сплошной: текст под ней не просвечивает.
                      stops: const [0.82, 1],
                      colors: [page, page.withValues(alpha: 0)],
                    ),
                  ),
                  child: const SizedBox.expand(),
                ),
              ),
            )
          : null,
      // По прозрачному фону AppBar считает тему тёмной и белит статус-бар.
      systemOverlayStyle: theme.brightness == Brightness.dark
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      automaticallyImplyLeading: false,
      leadingWidth: 60,
      leading: back == null
          ? null
          : Padding(
              padding: const EdgeInsets.only(left: 16),
              child: Center(
                child: GlassBackground(
                  child: SizedBox.square(
                    dimension: 44,
                    child: IconButtonTheme(data: round, child: back),
                  ),
                ),
              ),
            ),
      actions: actions.isEmpty && primary == null
          ? null
          : [
              // Высота кнопок фиксирована: крупнее 1.3 подпись не влезет.
              MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.3,
                child: Padding(
                  padding: const EdgeInsets.only(right: 16),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 8,
                    children: [
                      if (actions.isNotEmpty)
                        GlassBackground(
                          child: SizedBox(
                            height: 44,
                            child: IconButtonTheme(
                              data: round,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: actions,
                              ),
                            ),
                          ),
                        ),
                      if (primary != null)
                        Builder(builder: (c) => _primary(c, primary)),
                    ],
                  ),
                ),
              ),
            ],
    );
  }
}
