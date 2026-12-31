import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'ios_glass.dart';

class CustomAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final List<Widget>? actions;
  final Widget? leading;

  const CustomAppBar({
    super.key,
    required this.title,
    this.actions,
    this.leading,
  });

  @override
  Widget build(BuildContext context) {
    final titleWidget = Text(title, overflow: TextOverflow.ellipsis);
    if (!isIos) {
      return AppBar(title: titleWidget, leading: leading, actions: actions);
    }

    final back =
        leading ??
        ((ModalRoute.of(context)?.impliesAppBarDismissal ?? false)
            ? IconButton(
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                icon: const Icon(Icons.arrow_back_ios_new, size: 20),
                onPressed: () => Navigator.maybePop(context),
              )
            : null);
    final theme = Theme.of(context);
    return AppBar(
      title: titleWidget,
      centerTitle: true,
      titleTextStyle: theme.textTheme.titleMedium?.copyWith(
        fontSize: 17,
        fontWeight: FontWeight.w600,
        color: theme.colorScheme.onSurface,
      ),
      backgroundColor: Colors.transparent,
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
                  child: SizedBox.square(dimension: 44, child: back),
                ),
              ),
            ),
      actions: actions == null || actions!.isEmpty
          ? null
          : [
              Padding(
                padding: const EdgeInsets.only(right: 16),
                child: GlassBackground(
                  child: SizedBox(
                    height: 44,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: actions!,
                    ),
                  ),
                ),
              ),
            ],
    );
  }

  @override
  Size get preferredSize => const Size.fromHeight(64);
}
