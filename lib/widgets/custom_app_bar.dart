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
    final titleWidget = showLogo
        ? Row(
            children: [
              AppLogo(
                size: 32,
                showShadow: false,
                borderColor: Colors.white.withOpacity(0.35),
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
      backgroundColor: Theme.of(context).colorScheme.primary,
      foregroundColor: Colors.white,
      elevation: 0,
    );
  }

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);
}
