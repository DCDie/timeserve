// cupertino_ui приходит вместе с material_ui, локализации у них общие.
// ignore: depend_on_referenced_packages
import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoSlidingSegmentedControl;
import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import 'ios_glass.dart';

/// Пункт меню: на iOS значок и подпись (удаление красным), на Android текст.
PopupMenuItem<T> appMenuItem<T>(
  BuildContext context, {
  required T value,
  required IconData icon,
  required String label,
  bool destructive = false,
}) {
  if (!isIos) return PopupMenuItem(value: value, child: Text(label));
  final colors = Theme.of(context).colorScheme;
  final color = destructive ? colors.error : colors.onSurface;
  return PopupMenuItem(
    value: value,
    child: Row(
      spacing: 12,
      children: [
        Icon(icon, color: color),
        Flexible(
          child: Text(label, style: TextStyle(color: color)),
        ),
      ],
    ),
  );
}

/// iOS: смахивание влево показывает корзину и зовёт [onDelete] (вопрос или
/// «Отменить» — внутри него); строку убирает перестроение списка. Android: child.
class SwipeToDelete extends StatelessWidget {
  final Future<void> Function() onDelete;
  final Widget child;

  /// [key] обязателен и свой у каждой записи.
  const SwipeToDelete({
    required Key super.key,
    required this.onDelete,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    if (!isIos) return child;
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      customSemanticsActions: {
        const CustomSemanticsAction(label: 'Удалить'): onDelete,
      },
      child: Dismissible(
        key: key!,
        direction: DismissDirection.endToStart,
        confirmDismiss: (_) async {
          await onDelete();
          return false;
        },
        background: ColoredBox(
          color: colors.error,
          child: Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.only(right: 20),
              child: Icon(Icons.delete_outline, color: colors.onError),
            ),
          ),
        ),
        child: child,
      ),
    );
  }
}

/// Вкладки внутри экрана: Android TabBar, iOS сегменты на том же контроллере.
class SegmentedTabs extends StatelessWidget {
  final TabController controller;
  final List<String> labels;
  final ValueChanged<int> onTap;

  /// Только Android.
  final bool isScrollable;

  const SegmentedTabs({
    super.key,
    required this.controller,
    required this.labels,
    required this.onTap,
    this.isScrollable = false,
  });

  @override
  Widget build(BuildContext context) {
    if (!isIos) {
      return TabBar(
        controller: controller,
        isScrollable: isScrollable,
        onTap: onTap,
        tabs: [for (final label in labels) Tab(text: label)],
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) => CupertinoSlidingSegmentedControl<int>(
          groupValue: controller.index,
          onValueChanged: (i) {
            controller.index = i!;
            onTap(i);
          },
          children: {
            for (var i = 0; i < labels.length; i++)
              i: Padding(
                padding: const EdgeInsets.symmetric(vertical: 11),
                child: Text(
                  labels[i],
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    letterSpacing: sfTracking(14),
                    fontWeight: FontWeight.w600,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
              ),
          },
        ),
      ),
    );
  }
}
