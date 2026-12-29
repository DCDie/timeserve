import 'package:flutter/material.dart';

/// Метка посещения («Из дома», «Повторное», «Изучение»).
class VisitTag extends StatelessWidget {
  final String label;
  final Color background;
  final Color foreground;

  const VisitTag(
    this.label, {
    super.key,
    required this.background,
    required this.foreground,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(label, style: TextStyle(color: foreground, fontSize: 12)),
    );
  }
}
