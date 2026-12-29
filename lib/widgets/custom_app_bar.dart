import 'package:flutter/material.dart';
import 'app_logo.dart';

class CustomAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final List<Widget>? actions;
  final Widget? leading;
  final bool showLogo;

  const CustomAppBar({
    super.key,
    required this.title,
    this.actions,
    this.leading,
    this.showLogo = false,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    // В тёмной теме primary светлый, белые значки на нём не читаются.
    final dark = colorScheme.brightness == Brightness.dark;
    final foreground = dark
        ? colorScheme.onPrimaryContainer
        : colorScheme.onPrimary;
    final titleWidget = showLogo
        ? Row(
            children: [
              AppLogo(
                size: 32,
                showShadow: false,
                borderColor: foreground.withValues(alpha: 0.35),
              ),
              const SizedBox(width: 12),
              Expanded(child: Text(title, overflow: TextOverflow.ellipsis)),
            ],
          )
        : Text(title, overflow: TextOverflow.ellipsis);

    return AppBar(
      title: titleWidget,
      leading: leading,
      actions: actions,
      backgroundColor: dark
          ? colorScheme.primaryContainer
          : colorScheme.primary,
      foregroundColor: foreground,
      elevation: 0,
    );
  }

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);
}
