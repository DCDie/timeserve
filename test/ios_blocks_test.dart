import 'package:e_stand_assistant/main.dart';
import 'package:e_stand_assistant/utils/app_accent.dart';
import 'package:e_stand_assistant/widgets/app_dialog.dart';
import 'package:e_stand_assistant/widgets/custom_app_bar.dart';
import 'package:e_stand_assistant/widgets/date_chips.dart';
import 'package:e_stand_assistant/widgets/ios_controls.dart';
import 'package:e_stand_assistant/widgets/row_group.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final created = <Map<Object?, Object?>>[];

  setUp(() {
    created.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform_views, (call) async {
          if (call.method == 'create') {
            created.add(call.arguments as Map<Object?, Object?>);
          }
          return null;
        });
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
    AppAccent accent = AppAccent.blue,
    double textScale = 1,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(Brightness.light, accent),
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
    );
    await tester.pumpAndSettle();
  }

  double barTitleOpacity(WidgetTester tester) => tester
      .widget<AnimatedOpacity>(
        find.ancestor(
          of: find.descendant(
            of: find.byType(AppBar),
            matching: find.text('Участки'),
          ),
          matching: find.byType(AnimatedOpacity),
        ),
      )
      .opacity;

  iosTest('крупный заголовок, действие в шапке, новый акцент сразу', (
    tester,
  ) async {
    var tapped = 0;
    final action = PrimaryAction(
      icon: Icons.add,
      label: 'Участок',
      tooltip: 'Добавить участок',
      onPressed: () => tapped++,
    );
    expect(action.fab, isNull);
    final screen = Scaffold(
      extendBodyBehindAppBar: true,
      appBar: CustomAppBar(
        title: 'Участки',
        largeTitle: true,
        primaryAction: action,
      ),
      body: ListView(
        padding: EdgeInsets.zero,
        children: const [LargeTitle('Участки'), SizedBox(height: 2000)],
      ),
    );
    await pump(tester, screen);
    expect(barTitleOpacity(tester), 0);
    await tester.tap(find.byTooltip('Добавить участок'));
    expect(tapped, 1);
    await tester.drag(find.byType(ListView), const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(barTitleOpacity(tester), 1);

    final before = created.last['id'];
    await pump(tester, screen, accent: AppAccent.green);
    expect(created.last['id'], isNot(before));
  });

  iosTest('карточка строк, удаление смахиванием, меню', (tester) async {
    var deleted = 0;
    await pump(
      tester,
      Scaffold(
        body: RowGroup(
          children: [
            SwipeToDelete(
              key: const ValueKey(1),
              onDelete: () async => deleted++,
              child: const ListTile(title: Text('первая')),
            ),
            const ListTile(title: Text('вторая')),
          ],
        ),
      ),
    );
    expect(find.byType(Divider), findsOneWidget);
    await tester.drag(find.text('первая'), const Offset(-600, 0));
    await tester.pumpAndSettle();
    expect(deleted, 1);
    expect(find.text('первая'), findsOneWidget);
  });

  iosTest('окно подтверждения возвращает ответ и при крупном шрифте', (
    tester,
  ) async {
    for (final (scale, answer) in [(1.0, true), (2.0, false)]) {
      bool? result;
      await pump(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () async => result = await confirmDialog(
              context,
              title: 'Удалить участок 12?',
              text: 'Дома и записи участка пропадут.',
              confirm: 'Удалить',
              destructive: true,
            ),
            child: const Text('открыть'),
          ),
        ),
        textScale: scale,
      );
      await tester.tap(find.text('открыть'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      await tester.tap(find.text(answer ? 'Удалить' : 'Отмена'));
      await tester.pumpAndSettle();
      expect(result, answer);
    }
  });

  iosTest('дата барабаном в листе, в пределах', (tester) async {
    DateTime? picked;
    await pump(
      tester,
      Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async => picked = await pickDate(
              context,
              initialDate: DateTime(2026, 5, 3, 12),
              firstDate: DateTime(2020),
              lastDate: DateTime(2026, 5, 3, 12),
            ),
            child: const Text('открыть'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('открыть'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Готово'));
    await tester.pumpAndSettle();
    expect(picked, DateTime(2026, 5, 3));
  });

  iosTest('сегменты переключают общий контроллер', (tester) async {
    final controller = TabController(length: 2, vsync: const TestVSync());
    addTearDown(controller.dispose);
    int? tapped;
    await pump(
      tester,
      Scaffold(
        body: SegmentedTabs(
          controller: controller,
          labels: const ['Дома 6', 'Записи 2'],
          onTap: (i) => tapped = i,
        ),
      ),
      textScale: 2,
    );
    await tester.tap(find.text('Записи 2'));
    await tester.pumpAndSettle();
    expect((controller.index, tapped), (1, 1));
  });
}
