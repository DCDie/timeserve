import 'package:flutter/material.dart';

import '../../models/visit.dart';
import 'add_visit_screen.dart';

/// Записать разговор. Без [visit] сначала выбирают человека или создают нового.
Future<void> showTalkSheet(BuildContext context, {Visit? visit}) async {
  await Navigator.of(
    context,
  ).push(MaterialPageRoute(builder: (_) => const AddVisitScreen()));
}
