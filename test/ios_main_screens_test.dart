import 'dart:io';

import 'package:e_stand_assistant/main.dart';
import 'package:e_stand_assistant/models/hour_entry.dart';
import 'package:e_stand_assistant/providers/hours_provider.dart';
import 'package:e_stand_assistant/providers/settings_provider.dart';
import 'package:e_stand_assistant/providers/stand_auth_provider.dart';
import 'package:e_stand_assistant/providers/stand_bookings_provider.dart';
import 'package:e_stand_assistant/providers/visits_provider.dart';
import 'package:e_stand_assistant/screens/hours/hours_screen.dart';
import 'package:e_stand_assistant/screens/settings/settings_screen.dart';
import 'package:e_stand_assistant/screens/statistics/statistics_screen.dart';
import 'package:e_stand_assistant/services/storage_service.dart';
import 'package:e_stand_assistant/widgets/custom_app_bar.dart';
import 'package:e_stand_assistant/widgets/ios_glass.dart';
import 'package:e_stand_assistant/widgets/long_day_dialog.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

void main() {
  late Directory tempDir;
  late StorageService storage;
  late HoursProvider hours;

  setUpAll(() => initializeDateFormatting('ru'));

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('ios_main_test_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform_views, (_) async {
          return null;
        });
  });

  tearDown(() async {
    await Hive.close();
    await tempDir.delete(recursive: true);
  });

  void iosTest(String name, Future<void> Function(WidgetTester) body) {
    testWidgets(name, (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      try {
        await body(tester);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  }

  Future<void> pump(
    WidgetTester tester,
    Widget home, {
    double width = 393,
    double textScale = 1,
  }) async {
    tester.view
      ..physicalSize = Size(width, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      storage = StorageService(hiveDirectoryPathOverride: tempDir.path);
      await storage.init();
      await storage.addHourEntry(
        HourEntry(date: DateTime.now(), hours: 1.75, creditHours: 0),
      );
      hours = HoursProvider(storage);
    });
    final settings = SettingsProvider(storage);
    final bookings = StandBookingsProvider();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider.value(value: storage),
          ChangeNotifierProvider.value(value: hours),
          ChangeNotifierProvider(create: (_) => VisitsProvider(storage)),
          ChangeNotifierProvider.value(value: settings),
          ChangeNotifierProvider.value(value: bookings),
          ChangeNotifierProvider(
            create: (_) => StandAuthProvider(settings, bookings),
          ),
        ],
        child: MaterialApp(
          theme: buildAppTheme(Brightness.light),
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          supportedLocales: const [Locale('ru')],
          locale: const Locale('ru'),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: home,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  // Запись в Hive — настоящий IO.
  Future<void> write(WidgetTester tester, Future<void> Function() act) async {
    await tester.runAsync(() async {
      await act();
      // Смахивание зовёт удаление только после анимации.
      await tester.pumpAndSettle();
      await Future<void>.delayed(const Duration(milliseconds: 200));
      // Анимации, начатые здесь, должны закончиться до конца теста.
      await tester.pumpAndSettle();
    });
    await tester.pumpAndSettle();
  }

  iosTest('Главное: «Записать», форма над клавиатурой, смахивание', (
    tester,
  ) async {
    await pump(tester, const HoursScreen());
    expect(find.byType(LargeTitle), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsNothing);
    final capsule = find.ancestor(
      of: find.text('Записать'),
      matching: find.byType(GlassBackground),
    );
    expect(tester.getSize(capsule).height, 44);

    await tester.tap(find.text('Записать'));
    await tester.pumpAndSettle();
    // Лист серый: белые строки на нём видны.
    final sheet = tester.widget<ColoredBox>(
      find
          .ancestor(
            of: find.text('Часы'),
            matching: find.byWidgetPredicate(
              (w) => w is ColoredBox && w.color.a > 0.8 && w.color.a < 0.9,
            ),
          )
          .first,
    );
    final card = Theme.of(
      tester.element(find.text('Часы')),
    ).colorScheme.surfaceContainer;
    expect(sheet.color.withValues(alpha: 1), isNot(card));
    await tester.tap(find.text('Часы'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Плюс час'));
    tester.view.viewInsets = const FakeViewPadding(bottom: 336);
    await tester.pumpAndSettle();
    expect(
      tester.getRect(find.text('Сохранить')).bottom,
      lessThanOrEqualTo(800 - 336),
    );
    tester.view.resetViewInsets();
    await tester.tap(find.byTooltip('Закрыть'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Выйти'));
    await tester.pumpAndSettle();

    final row = find.text('Служение 1:45', findRichText: true);
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await write(tester, () => tester.drag(row, const Offset(-350, 0)));
    expect(hours.hourEntries, isEmpty);
    await write(tester, () => tester.tap(find.text('Отменить')));
    expect(hours.hourEntries, hasLength(1));
    await tester.pump(const Duration(seconds: 6));
  });

  iosTest('круг стекла 44×44', (tester) async {
    await pump(
      tester,
      Scaffold(
        appBar: CustomAppBar(
          title: 'x',
          leading: const AppBackButton(),
          actions: [
            IconButton(icon: const Icon(Icons.more_horiz), onPressed: () {}),
          ],
          primaryAction: PrimaryAction(
            icon: Icons.add,
            label: 'y',
            onPressed: () {},
          ),
        ),
      ),
    );
    final glass = find.byType(GlassBackground);
    expect(glass, findsNWidgets(3));
    for (var i = 0; i < 3; i++) {
      expect(tester.getSize(glass.at(i)), const Size.square(44));
    }
  });

  iosTest('окно «больше суток» возвращает ответ', (tester) async {
    bool? result;
    await pump(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () async => result = await confirmLongDay(context, 30, 0),
          child: const Text('открыть'),
        ),
      ),
    );
    for (final (label, answer) in [('Записать', true), ('Исправить', false)]) {
      await tester.tap(find.text('открыть'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(result, answer);
    }
  });

  for (final (name, screen) in [
    ('Главное', const HoursScreen()),
    ('Статистика', const StatisticsScreen()),
    ('Настройки', const SettingsScreen()),
  ]) {
    iosTest('$name: крупный заголовок, 320 pt и текст 200%', (tester) async {
      await pump(tester, screen, width: 320, textScale: 2);
      expect(find.byType(LargeTitle), findsOneWidget);
      // Без кнопок в шапке над заголовком нет пустой строки.
      if (name != 'Главное') {
        expect(tester.getTopLeft(find.byType(LargeTitle)).dy, 0);
        final text = find.descendant(
          of: find.byType(LargeTitle),
          matching: find.text(name),
        );
        expect(tester.getTopLeft(text).dy, lessThan(20));
      }
      final scroll = find.byType(Scrollable).first;
      for (var i = 0; i < 8; i++) {
        await tester.drag(scroll, const Offset(0, -500));
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);
    });
  }

  iosTest('форма часов: 320 pt и текст 200%', (tester) async {
    await pump(tester, const HoursScreen(), width: 320, textScale: 2);
    await tester.tap(find.text('Записать'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Часы'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Плюс час'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Статистика и Настройки: заголовок ниже выреза', (tester) async {
    for (final screen in const [StatisticsScreen(), SettingsScreen()]) {
      await pump(tester, screen);
      tester.view
        ..padding = const FakeViewPadding(top: 59)
        ..viewPadding = const FakeViewPadding(top: 59);
      await tester.pumpAndSettle();
      final title = find.descendant(
        of: find.byType(LargeTitle),
        matching: find.byType(Text),
      );
      expect(tester.getTopLeft(title).dy, closeTo(63, 0.1));
    }
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
}
