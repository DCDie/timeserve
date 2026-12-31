import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'ios_glass.dart';

/// Ввод времени двумя числами с кнопками − и +. Значение — в минутах.
class HoursMinutesInput extends StatefulWidget {
  /// null — в полях ошибка; тогда они остаются как есть.
  final int? value;

  /// null, пока минут больше 59: сохранять такое нельзя.
  final ValueChanged<int?> onChanged;

  const HoursMinutesInput({
    super.key,
    required this.value,
    required this.onChanged,
  });

  @override
  State<HoursMinutesInput> createState() => _HoursMinutesInputState();
}

class _HoursMinutesInputState extends State<HoursMinutesInput> {
  final _hours = TextEditingController();
  final _minutes = TextEditingController();

  int get _h => int.tryParse(_hours.text) ?? 0;
  int get _m => int.tryParse(_minutes.text) ?? 0;
  int? get _value => _m > 59 ? null : _h * 60 + _m;

  @override
  void initState() {
    super.initState();
    _show(widget.value ?? 0);
  }

  @override
  void didUpdateWidget(HoursMinutesInput old) {
    super.didUpdateWidget(old);
    final value = widget.value;
    // Переписываем только чужое изменение, не то, что набирают сейчас.
    if (value != null && value != old.value && value != _value) _show(value);
  }

  @override
  void dispose() {
    _hours.dispose();
    _minutes.dispose();
    super.dispose();
  }

  void _show(int total) {
    _hours.text = total == 0 ? '' : '${total ~/ 60}';
    _minutes.text = total == 0 ? '' : '${total % 60}';
  }

  void _typed() {
    setState(() {});
    widget.onChanged(_value);
  }

  void _step(int delta) {
    final total = _h * 60 + _m + delta;
    _show(total < 0 ? 0 : total);
    _typed();
  }

  Widget _field(
    TextEditingController controller,
    String label,
    int step,
    String less,
    String more, {
    bool bad = false,
  }) {
    if (isIos) {
      return _iosField(controller, label, step, less, more, bad: bad);
    }
    return Row(
      children: [
        IconButton(
          tooltip: less,
          icon: const Icon(Icons.remove),
          onPressed: () => _step(-step),
        ),
        Expanded(
          child: TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineMedium,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(3),
            ],
            decoration: InputDecoration(
              labelText: label,
              floatingLabelBehavior: FloatingLabelBehavior.always,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 4,
                vertical: 14,
              ),
              // Только красная рамка; текст ошибки — под обоими полями.
              error: bad ? const SizedBox.shrink() : null,
            ),
            onChanged: (_) => _typed(),
          ),
        ),
        IconButton(
          tooltip: more,
          icon: const Icon(Icons.add),
          onPressed: () => _step(step),
        ),
      ],
    );
  }

  /// iOS: карточка с крупным числом и капсулой «− | +» под ним.
  Widget _iosField(
    TextEditingController controller,
    String label,
    int step,
    String less,
    String more, {
    required bool bad,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    Widget button(String tooltip, IconData icon, int delta) => Expanded(
      child: IconButton(
        tooltip: tooltip,
        color: colors.onSurface,
        icon: Icon(icon),
        onPressed: () => _step(delta),
      ),
    );
    return Material(
      color: theme.inputDecorationTheme.fillColor ?? colors.surfaceContainer,
      borderRadius: BorderRadius.circular(26),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            ExcludeSemantics(
              child: Text(
                label,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
            Semantics(
              label: label,
              child: TextField(
                controller: controller,
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: bad ? colors.error : colors.onSurface,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(3),
                ],
                decoration: const InputDecoration(
                  hintText: '0',
                  filled: false,
                  isDense: true,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: EdgeInsets.symmetric(vertical: 4),
                ),
                onChanged: (_) => _typed(),
              ),
            ),
            Material(
              color: iosGrey(colors.brightness),
              shape: const StadiumBorder(),
              child: Row(
                children: [
                  button(less, Icons.remove, -step),
                  SizedBox(
                    height: 24,
                    child: VerticalDivider(
                      width: 1,
                      color: colors.outlineVariant,
                    ),
                  ),
                  button(more, Icons.add, step),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bad = _m > 59;
    final hours = _field(_hours, 'часы', 60, 'Минус час', 'Плюс час');
    final minutes = _field(
      _minutes,
      'минуты',
      15,
      'Минус 15 минут',
      'Плюс 15 минут',
      bad: bad,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            // Узко или крупный шрифт — в столбик, иначе подписи обрезаются.
            final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
            if (constraints.maxWidth < (isIos ? 260 : 320) * scale) {
              return Column(
                children: [hours, const SizedBox(height: 12), minutes],
              );
            }
            return Row(
              children: [
                Expanded(child: hours),
                const SizedBox(width: 8),
                Expanded(child: minutes),
              ],
            );
          },
        ),
        if (bad)
          Semantics(
            liveRegion: true,
            child: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'Минут не больше 59',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
