import 'package:material_ui/material_ui.dart';

import '../../models/hour_entry.dart';
import '../../widgets/quick_add_hours_sheet.dart';

/// Обёртка для экранов, открывающих форму часов отдельной страницей
/// (Статистика). Сама форма — [QuickAddHoursSheet].
class AddHoursScreen extends StatelessWidget {
  final HourEntry? entryToEdit;

  const AddHoursScreen({super.key, this.entryToEdit});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Клавиатуру обходит сам лист.
      resizeToAvoidBottomInset: false,
      body: SafeArea(
        bottom: false,
        child: Align(
          alignment: Alignment.bottomCenter,
          child: QuickAddHoursSheet(entry: entryToEdit),
        ),
      ),
    );
  }
}
