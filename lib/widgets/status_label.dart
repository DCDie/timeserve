import 'package:material_ui/material_ui.dart';

import '../models/visit.dart';
import '../utils/app_accent.dart';

/// Обе отметки сразу — это изучение: везде одинаково.
VisitStatus visitStatus(Visit v) => v.isStudy
    ? VisitStatus.study
    : v.isReturnVisit
    ? VisitStatus.repeat
    : VisitStatus.firstTalk;

/// Статусы посещений и квартир: значок и слово, не только цвет.
enum VisitStatus {
  refusal('Ярый отказ', Icons.block),
  repeat('Повторное', Icons.replay),
  study('Изучение', Icons.menu_book),
  firstTalk('Первый разговор', Icons.chat),
  notHome('Не застал', Icons.door_front_door);

  const VisitStatus(this.label, this.icon);

  final String label;
  final IconData icon;

  // Смысл статуса не должен меняться вместе с цветом приложения, поэтому
  // цвета берутся из синей схемы. Кеш: строится на каждую плитку.
  static final _fixed = {
    for (final b in Brightness.values)
      b: ColorScheme.fromSeed(seedColor: AppAccent.blue.seed, brightness: b),
  };

  Color background(ColorScheme c) => switch (this) {
    refusal => _fixed[c.brightness]!.errorContainer,
    repeat => _fixed[c.brightness]!.secondaryContainer,
    study => _fixed[c.brightness]!.primaryContainer,
    firstTalk => c.surfaceContainerHighest,
    notHome => _fixed[c.brightness]!.tertiaryContainer,
  };

  Color foreground(ColorScheme c) => switch (this) {
    refusal => _fixed[c.brightness]!.onErrorContainer,
    repeat => _fixed[c.brightness]!.onSecondaryContainer,
    study => _fixed[c.brightness]!.onPrimaryContainer,
    firstTalk => c.onSurface,
    notHome => _fixed[c.brightness]!.onTertiaryContainer,
  };
}

class StatusLabel extends StatelessWidget {
  final VisitStatus status;

  const StatusLabel(this.status, {super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final color = status.foreground(colors);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: status.background(colors),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(status.icon, size: 18, color: color),
            const SizedBox(width: 4),
            Flexible(
              child: Text(status.label, style: TextStyle(color: color)),
            ),
          ],
        ),
      ),
    );
  }
}
