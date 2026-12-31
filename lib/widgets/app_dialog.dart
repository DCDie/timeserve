import 'package:material_ui/material_ui.dart';

import 'ios_glass.dart';

/// Кнопка [AppDialog]; закрывает окно сама [onPressed] через Navigator.pop.
class DialogAction {
  final String label;
  final VoidCallback onPressed;
  final bool destructive;

  /// Залитая кнопка с автофокусом.
  final bool primary;

  const DialogAction(
    this.label,
    this.onPressed, {
    this.destructive = false,
    this.primary = false,
  });
}

/// Вместо AlertDialog внутри showDialog: на iOS стеклянная панель.
class AppDialog extends StatelessWidget {
  final String? title;
  final Widget? content;
  final List<DialogAction> actions;

  /// Как у AlertDialog; на iOS прокручивается всегда.
  final bool scrollable;

  const AppDialog({
    super.key,
    this.title,
    this.content,
    this.actions = const [],
    this.scrollable = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    if (!isIos) {
      return AlertDialog(
        scrollable: scrollable,
        title: title == null ? null : Text(title!),
        content: content,
        actions: actions.isEmpty
            ? null
            : [
                for (final a in actions)
                  a.primary
                      ? FilledButton(
                          autofocus: true,
                          onPressed: a.onPressed,
                          child: Text(a.label),
                        )
                      : TextButton(
                          onPressed: a.onPressed,
                          child: Text(
                            a.label,
                            style: a.destructive
                                ? TextStyle(color: colors.error)
                                : null,
                          ),
                        ),
              ],
      );
    }
    Widget button(DialogAction a) => FilledButton(
      autofocus: a.primary,
      style: a.primary
          ? null
          : FilledButton.styleFrom(
              backgroundColor: iosGrey(theme.brightness),
              foregroundColor: a.destructive ? colors.error : colors.onSurface,
            ),
      onPressed: a.onPressed,
      child: Text(a.label, textAlign: TextAlign.center),
    );
    final stacked =
        actions.length != 2 || MediaQuery.textScalerOf(context).scale(17) > 22;
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 340),
        child: GlassBackground(
          radius: 34,
          tint: colors.surface.withValues(alpha: 0.8),
          child: Semantics(
            scopesRoute: true,
            namesRoute: true,
            explicitChildNodes: true,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: [
                  if (title != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                      child: Semantics(
                        header: true,
                        child: Text(
                          title!,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontSize: 17,
                            letterSpacing: sfTracking(17),
                            fontWeight: FontWeight.w600,
                            color: colors.onSurface,
                          ),
                        ),
                      ),
                    ),
                  if (content != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: DefaultTextStyle.merge(
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontSize: 15,
                          letterSpacing: sfTracking(15),
                          color: colors.onSurface,
                        ),
                        child: content!,
                      ),
                    ),
                  if (actions.isNotEmpty)
                    stacked
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            spacing: 8,
                            children: [for (final a in actions) button(a)],
                          )
                        : Row(
                            spacing: 8,
                            children: [
                              for (final a in actions)
                                Expanded(child: button(a)),
                            ],
                          ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// «Отмена» и подтверждение; true только по подтверждению.
Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  String? text,
  required String confirm,
  String cancel = 'Отмена',
  bool destructive = false,
  bool scrollable = false,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AppDialog(
      title: title,
      content: text == null ? null : Text(text),
      scrollable: scrollable,
      actions: [
        DialogAction(cancel, () => Navigator.pop(context, false)),
        DialogAction(
          confirm,
          () => Navigator.pop(context, true),
          destructive: destructive,
        ),
      ],
    ),
  );
  return confirmed == true;
}
