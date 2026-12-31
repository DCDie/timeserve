import 'dart:async';

import 'package:e_stand_assistant/widgets/update_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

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
}
