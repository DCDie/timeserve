import 'package:material_ui/material_ui.dart';

class AppLogo extends StatelessWidget {
  final double size;
  final bool showShadow;
  final Color? backgroundColor;
  final Color? iconColor;
  final Color? borderColor;

  const AppLogo({
    super.key,
    this.size = 80,
    this.showShadow = true,
    this.backgroundColor,
    this.iconColor,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final baseColor = backgroundColor ?? colorScheme.primary;
    // Slightly tone down the color so it matches the rest of the app palette.
    final bgColor =
        backgroundColor ??
        Color.alphaBlend(Colors.black.withOpacity(0.08), baseColor);
    final fgColor = iconColor ?? colorScheme.onPrimary;

    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(size * 0.25),
        border: borderColor != null
            ? Border.all(color: borderColor!, width: size * 0.05)
            : null,
        boxShadow: showShadow
            ? [
                BoxShadow(
                  color: bgColor.withOpacity(0.3),
                  blurRadius: size * 0.25,
                  spreadRadius: size * 0.08,
                ),
              ]
            : [],
      ),
      child: Icon(Icons.access_time, size: size * 0.6, color: fgColor),
    );
  }
}
