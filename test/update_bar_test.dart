import 'dart:async';
import 'dart:io';

import 'package:e_stand_assistant/providers/settings_provider.dart';
import 'package:e_stand_assistant/providers/stand_auth_provider.dart';
import 'package:e_stand_assistant/providers/stand_bookings_provider.dart';
import 'package:e_stand_assistant/screens/settings/settings_screen.dart';
import 'package:e_stand_assistant/services/storage_service.dart';
import 'package:e_stand_assistant/widgets/update_bar.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:provider/provider.dart';

void main() {
  late List<String> calls;

  Future<void> pump(
    WidgetTester tester, {
    String? version,
    Future<Object?> Function()? update,
  }) async {
    calls = [];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      UpdateBar.channel,
      (call) async {
        calls.add(call.method);
        return call.method == 'check' ? version : await update?.call();
      },
    );
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(bottomNavigationBar: UpdateBar())),
    );
    await tester.pump();
  }

  FilledButton button(WidgetTester tester) =>
      tester.widget(find.byType(FilledButton));

  testWidgets('без обновления ничего не занимает', (tester) async {
    await pump(tester);
    expect(calls, ['check']);
    expect(tester.getSize(find.byType(UpdateBar)).height, 0);
  });

  testWidgets('скачивание, потом снова кнопка после ошибки', (tester) async {
    final done = Completer<Object?>();
    await pump(tester, version: '1.0.40', update: () => done.future);
    expect(find.text('Доступна версия 1.0.40'), findsOneWidget);

    await tester.tap(find.text('Обновить'));
    await tester.pump();
    expect(calls, ['check', 'update']);
    expect(find.text('Скачиваю обновление…'), findsOneWidget);
    expect(button(tester).onPressed, isNull);

    done.completeError(PlatformException(code: 'update_failed'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Доступна версия 1.0.40'), findsOneWidget);
    expect(button(tester).onPressed, isNotNull);
  });

  testWidgets('«Позже» прячет, в том числе после возврата', (tester) async {
    await pump(tester, version: '1.0.40');
    await tester.tap(find.byTooltip('Позже'));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(find.text('Обновить'), findsNothing);
    expect(calls, ['check']);
  });

  testWidgets('помещается на 320 px с крупным шрифтом', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pump(tester, version: '1.0.40');
    expect(tester.takeException(), isNull);
  });

  testWidgets('на iOS канал не вызывается', (tester) async {
    await pump(tester, version: '1.0.40');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(calls, isEmpty);
    expect(find.text('Обновить'), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  Future<void> pumpSettings(
    WidgetTester tester,
    Future<Object?> Function() forced,
  ) async {
    calls = [];
    tester.view
      ..physicalSize = const Size(375, 2000)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      UpdateBar.channel,
      (call) async {
        calls.add('${call.method} ${call.arguments}');
        if (call.arguments == true) return forced();
        return '1.0.42';
      },
    );
    late Directory dir;
    late StorageService storage;
    await tester.runAsync(() async {
      dir = await Directory.systemTemp.createTemp('update_bar_test_');
      storage = StorageService(hiveDirectoryPathOverride: dir.path);
      await storage.init();
    });
    addTearDown(
      () => tester.runAsync(() async {
        await Hive.close();
        await dir.delete(recursive: true);
      }),
    );
    final settings = SettingsProvider(storage);
    final bookings = StandBookingsProvider();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider.value(value: storage),
          ChangeNotifierProvider.value(value: settings),
          ChangeNotifierProvider(
            create: (_) => StandAuthProvider(settings, bookings),
          ),
          ChangeNotifierProvider.value(value: bookings),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: SettingsScreen(),
            bottomNavigationBar: UpdateBar(),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  final checkButton = find.widgetWithIcon(ListTile, Icons.system_update_outlined);

  testWidgets('проверка по кнопке возвращает панель после «Позже»', (
    tester,
  ) async {
    final done = Completer<Object?>();
    var first = true;
    await pumpSettings(tester, () async {
      if (!first) return '1.0.42';
      first = false;
      return done.future;
    });
    await tester.tap(find.byTooltip('Позже'));
    await tester.pump();

    await tester.tap(checkButton);
    await tester.pump();
    expect(calls.last, 'check true');
    expect(tester.widget<ListTile>(checkButton).onTap, isNull);
    done.complete('1.0.42');
    await tester.pump();
    await tester.pump();
    expect(find.text('Доступна версия 1.0.42'), findsOneWidget);
    expect(tester.widget<ListTile>(checkButton).onTap, isNotNull);

    // Та же версия второй раз.
    await tester.tap(find.byTooltip('Позже'));
    await tester.pump();
    await tester.tap(checkButton);
    await tester.pump();
    expect(find.text('Доступна версия 1.0.42'), findsOneWidget);
  });

  testWidgets('проверка по кнопке: новой версии нет', (tester) async {
    await pumpSettings(tester, () async => null);
    await tester.tap(checkButton);
    await tester.pumpAndSettle();
    expect(find.text('У вас последняя версия'), findsOneWidget);
  });

  testWidgets('проверка по кнопке: нет сети', (tester) async {
    await pumpSettings(
      tester,
      () async => throw PlatformException(code: 'check_failed'),
    );
    await tester.tap(checkButton);
    await tester.pumpAndSettle();
    expect(
      find.text('Не удалось проверить обновления. Проверьте интернет.'),
      findsOneWidget,
    );
  });

  testWidgets('на iOS кнопки проверки нет', (tester) async {
    await pumpSettings(tester, () async => null);
    expect(checkButton, findsNothing);
    expect(calls, isEmpty);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
}
