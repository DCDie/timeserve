import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'app_logo.dart';
import 'ios_glass.dart';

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
            // Иначе на iOS заголовок с логотипом не встанет по центру.
            mainAxisSize: isIos ? MainAxisSize.min : MainAxisSize.max,
            children: [
              AppLogo(
                size: 32,
                showShadow: false,
                borderColor: Theme.of(context).colorScheme.outlineVariant,
              ),
              const SizedBox(width: 12),
              Flexible(
                fit: isIos ? FlexFit.loose : FlexFit.tight,
                child: Text(title, overflow: TextOverflow.ellipsis),
              ),
            ],
          )
        : Text(title, overflow: TextOverflow.ellipsis);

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
