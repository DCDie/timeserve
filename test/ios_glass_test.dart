import 'package:e_stand_assistant/main.dart';
import 'package:e_stand_assistant/screens/home/home_screen.dart';
import 'package:e_stand_assistant/widgets/app_sheet.dart';
import 'package:e_stand_assistant/widgets/custom_app_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final created = <Map<Object?, Object?>>[];
  final ios = TargetPlatformVariant.only(TargetPlatform.iOS);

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

  Future<void> pump(WidgetTester tester, Widget home) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(Brightness.light),
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        supportedLocales: const [Locale('ru')],
        locale: const Locale('ru'),
        home: home,
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('панель вкладок нативная и передаёт нажатие', (tester) async {
    final calls = <MethodCall>[];
    var tab = 2;
    await pump(
      tester,
      Scaffold(
        bottomNavigationBar: AppNavigationBar(
          currentIndex: tab,
          onSelected: (i) => tab = i,
        ),
      ),
    );
    expect(find.byType(NavigationBar), findsNothing);
    expect(created.single['viewType'], 'timeserve/glass_tab_bar');

    final name = 'timeserve/glass_tab_bar/${created.single['id']}';
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      MethodChannel(name),
      (call) async => calls.add(call),
    );
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      name,
      const StandardMethodCodec().encodeMethodCall(
        const MethodCall('selected', 3),
      ),
      (_) {},
    );
    expect(tab, 3);
  }, variant: ios);

  testWidgets('«назад» возвращает, действия нажимаются', (tester) async {
    var tapped = 0;
    await pump(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => Scaffold(
                appBar: CustomAppBar(
                  title: 'Дом',
                  actions: [
                    IconButton(
                      tooltip: 'Изменить',
                      icon: const Icon(Icons.edit),
                      onPressed: () => tapped++,
                    ),
                  ],
                ),
              ),
            ),
          ),
          child: const Text('открыть'),
        ),
      ),
    );
    await tester.tap(find.text('открыть'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Изменить'));
    expect(tapped, 1);
    await tester.tap(find.byTooltip('Назад'));
    await tester.pumpAndSettle();
    expect(find.text('Дом'), findsNothing);
  }, variant: ios);

  testWidgets('лист с несохранённым переспрашивает', (tester) async {
    await pump(
      tester,
      Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showAppSheet<void>(
              context,
              builder: (_) => AppSheet(
                title: 'Часы',
                isDirty: () => true,
                children: const [Text('тело')],
              ),
            ),
            child: const Text('открыть'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('открыть'));
    await tester.pumpAndSettle();
    for (final leave in <Future<void> Function()>[
      () => tester.tap(find.byTooltip('Закрыть')),
      () => tester.drag(find.text('Часы'), const Offset(0, 200)),
    ]) {
      await leave();
      await tester.pumpAndSettle();
      expect(find.text('Выйти без сохранения?'), findsOneWidget);
      await tester.tap(find.text('Остаться'));
      await tester.pumpAndSettle();
      expect(find.text('тело'), findsOneWidget);
    }
  }, variant: ios);

  testWidgets('на Android панель прежняя', (tester) async {
    await pump(
      tester,
      Scaffold(
        bottomNavigationBar: AppNavigationBar(
          currentIndex: 2,
          onSelected: (_) {},
        ),
      ),
    );
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(created, isEmpty);
  });
}
