import 'package:material_ui/material_ui.dart';

/// Спрашивает перед выходом из формы, если в ней есть несохранённое.
///
/// Перехватывает только `maybePop` (системный «назад», стандартная кнопка в
/// AppBar, тап по затемнению). Своя кнопка «назад» должна звать `maybePop`;
/// `Navigator.pop` после сохранения проходит без вопроса.
class UnsavedChangesGuard extends StatelessWidget {
  final List<Listenable> listenables;
  final bool Function() isDirty;
  final String message;
  final Widget child;

  const UnsavedChangesGuard({
    super.key,
    required this.listenables,
    required this.isDirty,
    required this.child,
    this.message = 'Введённые данные пропадут.',
  });

  Future<void> _confirmExit(BuildContext context) async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Выйти без сохранения?'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Остаться'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              'Выйти',
              style: TextStyle(color: Theme.of(ctx).colorScheme.error),
            ),
          ),
        ],
      ),
    );
    if (leave == true && context.mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge(listenables),
      child: child,
      builder: (context, child) => PopScope(
        canPop: !isDirty(),
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _confirmExit(context);
        },
        child: child!,
      ),
    );
  }
}
