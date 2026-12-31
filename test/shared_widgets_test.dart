import 'dart:io';

import 'package:e_stand_assistant/main.dart';
import 'package:e_stand_assistant/screens/home/home_screen.dart';
import 'package:e_stand_assistant/widgets/app_sheet.dart';
import 'package:e_stand_assistant/widgets/date_chips.dart';
import 'package:e_stand_assistant/widgets/hours_minutes_input.dart';
import 'package:e_stand_assistant/widgets/undo_snack_bar.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pump(
    WidgetTester tester,
    Widget body, {
    double width = 400,
    double textScale = 1,
  }) async {
    tester.view
      ..physicalSize = Size(width, 700)
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(Brightness.light),
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        supportedLocales: const [Locale('ru')],
        locale: const Locale('ru'),
        home: Scaffold(body: body),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('даты: вчера и другой день', (tester) async {
    var date = DateUtils.dateOnly(DateTime.now());
    await pump(
      tester,
      StatefulBuilder(
        builder: (context, setState) =>
            DateChips(value: date, onChanged: (d) => setState(() => date = d)),
      ),
    );
    final now = DateTime.now();
    await tester.tap(find.text('Вчера'));
    await tester.pump();
    expect(date, DateTime(now.year, now.month, now.day - 1));
    await tester.tap(find.text('Другой день'));
    await tester.pumpAndSettle();
    expect(find.byType(DatePickerDialog), findsOneWidget);
    // Локализация material_ui: выбор даты остаётся русским.
    expect(find.text('Выберите дату'), findsOneWidget);
    expect(find.text('Отмена'), findsOneWidget);
    expect(find.text('ОК'), findsOneWidget);
  });

  testWidgets('календарь не растёт вместе с крупным шрифтом', (tester) async {
    await pump(
      tester,
      DateChips(value: DateTime(2020, 12, 15), onChanged: (_) {}),
      textScale: 2,
    );
    await tester.tap(find.text('Другой день'));
    await tester.pumpAndSettle();
    final context = tester.element(find.byType(CalendarDatePicker));
    expect(MediaQuery.textScalerOf(context).scale(10), 13);
  });

  testWidgets('подпись даты', (tester) async {
    await pump(
      tester,
      DateChips(value: DateTime(2020, 12, 15), onChanged: (_) {}),
    );
    expect(find.textContaining('Вторник, 15 декабря 2020'), findsOneWidget);
  });

  testWidgets('часы и минуты: шаги, ввод, ошибка', (tester) async {
    int? value = 0;
    await pump(
      tester,
      StatefulBuilder(
        builder: (context, setState) => HoursMinutesInput(
          value: value,
          onChanged: (v) => setState(() => value = v),
        ),
      ),
    );
    await tester.tap(find.byTooltip('Минус час'));
    expect(value, 0);
    await tester.tap(find.byTooltip('Плюс час'));
    await tester.tap(find.byTooltip('Плюс 15 минут'));
    await tester.pump();
    expect(value, 75);

    await tester.enterText(find.byType(TextField).last, '7a5');
    await tester.pump();
    expect(value, isNull);
    expect(find.text('75'), findsOneWidget);
    expect(find.text('Минут не больше 59'), findsOneWidget);

    await tester.tap(find.byTooltip('Минус 15 минут'));
    await tester.pump();
    expect(value, 120);
    expect(find.text('Минут не больше 59'), findsNothing);
  });

  for (final width in [320.0, 400.0]) {
    testWidgets('часы и минуты без переполнения, $width, шрифт 2', (
      tester,
    ) async {
      await pump(
        tester,
        HoursMinutesInput(value: 6045, onChanged: (_) {}),
        width: width,
        textScale: 2,
      );
      expect(tester.takeException(), isNull);
    });
  }

  Future<void> openSheet(WidgetTester tester, {required bool dirty}) async {
    await pump(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => showAppSheet<void>(
            context,
            builder: (_) => AppSheet(
              title: 'Часы',
              isDirty: () => dirty,
              footer: FilledButton(
                onPressed: () {},
                child: const Text('Сохранить'),
              ),
              children: const [Text('тело')],
            ),
          ),
          child: const Text('открыть'),
        ),
      ),
    );
    await tester.tap(find.text('открыть'));
    await tester.pumpAndSettle();
  }

  testWidgets('лист спрашивает при «Закрыть», назад, фоне и смахивании', (
    tester,
  ) async {
    await openSheet(tester, dirty: true);
    expect(tester.getSize(find.byType(FilledButton)), const Size(368, 56));

    for (final leave in <Future<void> Function()>[
      () => tester.tap(find.byTooltip('Закрыть')),
      () async => tester.binding.handlePopRoute(),
      () => tester.tapAt(const Offset(10, 10)),
      () => tester.drag(find.text('Часы'), const Offset(0, 200)),
      // Бросок короче половины листа закрывает его одной скоростью.
      () => tester.fling(find.text('Часы'), const Offset(0, 60), 2000),
    ]) {
      final top = tester.getTopLeft(find.text('тело'));
      await leave();
      await tester.pumpAndSettle();
      expect(find.text('Выйти без сохранения?'), findsOneWidget);
      await tester.tap(find.text('Остаться'));
      await tester.pumpAndSettle();
      // Лист на месте, а не застрял на полпути.
      expect(tester.getTopLeft(find.text('тело')), top);
    }
  });

  testWidgets('чистый лист закрывается смахиванием', (tester) async {
    await openSheet(tester, dirty: false);
    await tester.drag(find.text('Часы'), const Offset(0, 200));
    await tester.pumpAndSettle();
    expect(find.text('тело'), findsNothing);
  });

  testWidgets('«Отменить» держится 5 секунд и сам уходит', (tester) async {
    var undone = 0;
    await pump(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => showUndoSnackBar(
            ScaffoldMessenger.of(context),
            'Запись удалена',
            () => undone++,
          ),
          child: const Text('удалить'),
        ),
      ),
    );
    await tester.tap(find.text('удалить'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 4));
    expect(find.text('Запись удалена'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text('Запись удалена'), findsNothing);

    await tester.tap(find.text('удалить'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Отменить'));
    expect(undone, 1);
  });

  group('нижняя панель', () {
    // Тестовый шрифт вдвое шире настоящего, поэтому грузим Roboto из SDK.
    setUpAll(() async {
      final root = Platform.environment['FLUTTER_ROOT']!;
      final bytes = File(
        '$root/bin/cache/artifacts/material_fonts/Roboto-Medium.ttf',
      ).readAsBytesSync();
      await (FontLoader(
        'Roboto',
      )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
    });

    for (final scale in [1.0, 1.3, 2.0]) {
      testWidgets('подписи целиком на 320, шрифт $scale', (tester) async {
        var tab = 2;
        await pump(
          tester,
          Align(
            alignment: Alignment.bottomCenter,
            child: AppNavigationBar(
              currentIndex: tab,
              onSelected: (i) => tab = i,
            ),
          ),
          width: 320,
          textScale: scale,
        );
        expect(tester.takeException(), isNull);
        for (final label in [
          'Статистика',
          'Посещения',
          'Главное',
          'Участки',
          'Настройки',
        ]) {
          final text = tester.renderObject<RenderParagraph>(find.text(label));
          // Одна строка: слово не разорвано.
          expect(text.size.height, lessThan(16 * 1.3 + 1), reason: label);
          expect(text.text.style!.fontFamily, 'Roboto');
        }
        await tester.tap(find.text('Участки'));
        expect(tab, 3);
      });
    }
  });
}
