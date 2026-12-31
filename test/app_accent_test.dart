import 'dart:io';

import 'package:e_stand_assistant/main.dart';
import 'package:e_stand_assistant/models/user_settings.dart';
import 'package:e_stand_assistant/providers/examinations_provider.dart';
import 'package:e_stand_assistant/providers/hours_provider.dart';
import 'package:e_stand_assistant/providers/settings_provider.dart';
import 'package:e_stand_assistant/providers/stand_auth_provider.dart';
import 'package:e_stand_assistant/providers/stand_bookings_provider.dart';
import 'package:e_stand_assistant/providers/territories_provider.dart';
import 'package:e_stand_assistant/providers/territory_houses_provider.dart';
import 'package:e_stand_assistant/providers/territory_records_provider.dart';
import 'package:e_stand_assistant/providers/visit_records_provider.dart';
import 'package:e_stand_assistant/providers/visits_provider.dart';
import 'package:e_stand_assistant/screens/settings/accent_section.dart';
import 'package:e_stand_assistant/services/storage_service.dart';
import 'package:e_stand_assistant/utils/app_accent.dart';
import 'package:e_stand_assistant/widgets/ios_glass.dart';
import 'package:e_stand_assistant/widgets/status_label.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:provider/provider.dart';

double _contrast(Color a, Color b) {
  final x = a.computeLuminance() + 0.05, y = b.computeLuminance() + 0.05;
  return x > y ? x / y : y / x;
}

void main() {
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    group(platform.name, () {
      setUp(() => debugDefaultTargetPlatformOverride = platform);
      tearDown(() => debugDefaultTargetPlatformOverride = null);

      test('контраст всех цветов в обеих темах', () {
        for (final brightness in Brightness.values) {
          for (final accent in AppAccent.values) {
            final theme = buildAppTheme(brightness, accent);
            final c = theme.colorScheme;
            final style = theme.filledButtonTheme.style;
            final fill = style?.backgroundColor?.resolve({}) ?? c.primary;
            final onFill = style?.foregroundColor?.resolve({}) ?? c.onPrimary;
            final card = theme.cardTheme.color ?? c.surfaceContainerLow;
            for (final (what, a, b) in [
              ('onPrimary', c.onPrimary, c.primary),
              ('на фоне', c.primary, theme.scaffoldBackgroundColor),
              ('на карточке', c.primary, card),
              ('кнопка', onFill, fill),
            ]) {
              expect(
                _contrast(a, b),
                greaterThanOrEqualTo(4.5),
                reason: '${accent.name} ${brightness.name}: $what',
              );
            }
          }
        }
      });

      test('контраст элементов iOS', () {
        if (platform != TargetPlatform.iOS) return;
        for (final brightness in Brightness.values) {
          for (final accent in AppAccent.values) {
            final theme = buildAppTheme(brightness, accent);
            final c = theme.colorScheme;
            final page = theme.scaffoldBackgroundColor;
            final grey = iosGrey(brightness);
            final chips = theme.chipTheme;
            Color chipText(Set<WidgetState> s) =>
                WidgetStateProperty.resolveAs(chips.labelStyle!.color!, s);
            const on = {WidgetState.selected};
            for (final (what, a, b) in [
              ('чип выбран', chipText(on), chips.color!.resolve(on)!),
              ('чип', chipText({}), chips.color!.resolve({})!),
              ('чип в листе', chipText({}), Color.alphaBlend(grey, c.surface)),
              ('tonal на фоне', iosSoftTint(c), Color.alphaBlend(grey, page)),
              (
                'tonal на карточке',
                iosSoftTint(c),
                Color.alphaBlend(grey, c.surface),
              ),
              (
                '«Отменить»',
                theme.snackBarTheme.actionTextColor!,
                theme.snackBarTheme.backgroundColor!,
              ),
              ('меню «Удалить»', c.error, theme.popupMenuTheme.color!),
            ]) {
              expect(
                _contrast(a, b),
                greaterThanOrEqualTo(4.5),
                reason: '${accent.name} ${brightness.name}: $what',
              );
            }
          }
        }
      });

      test('статусы не зависят от цвета приложения', () {
        for (final brightness in Brightness.values) {
          List<Color> statusColors(AppAccent accent) {
            final c = buildAppTheme(brightness, accent).colorScheme;
            return [
              for (final s in VisitStatus.values)
                if (s != VisitStatus.firstTalk) ...[
                  s.background(c),
                  s.foreground(c),
                ],
            ];
          }

          for (final accent in AppAccent.values) {
            expect(statusColors(accent), statusColors(AppAccent.blue));
          }
        }
      });

      test('синий выглядит как раньше', () {
        for (final brightness in Brightness.values) {
          final dark = brightness == Brightness.dark;
          var before = ColorScheme.fromSeed(
            seedColor: const Color(0xFF2196F3),
            brightness: brightness,
          );
          if (platform == TargetPlatform.iOS) {
            final card = Color(dark ? 0xFF1C1C1E : 0xFFFFFFFF);
            final nested = Color(dark ? 0xFF2C2C2E : 0xFFFFFFFF);
            before = before.copyWith(
              primary: Color(dark ? 0xFF4AA3FF : 0xFF0068D6),
              onPrimary: dark ? Colors.black : Colors.white,
              error: Color(dark ? 0xFFFF6961 : 0xFFD70015),
              onError: dark ? Colors.black : Colors.white,
              surface: card,
              onSurface: dark ? Colors.white : Colors.black,
              onSurfaceVariant: Color(dark ? 0xFFA5A5AC : 0xFF65656B),
              surfaceContainerLowest: card,
              surfaceContainerLow: card,
              surfaceContainer: card,
              surfaceContainerHigh: nested,
              surfaceContainerHighest: Color(dark ? 0xFF2C2C2E : 0xFFE9E9EE),
              outlineVariant: Color(dark ? 0x99545458 : 0x333C3C43),
              surfaceTint: Colors.transparent,
            );
            expect(
              buildAppTheme(
                brightness,
              ).filledButtonTheme.style!.backgroundColor?.resolve({}),
              dark ? const Color(0xFF0A6FE0) : null,
            );
          }
          expect(buildAppTheme(brightness).colorScheme, before);
        }
      });
    });
  }

  test('неизвестное имя — синий', () {
    expect(AppAccent.fromName(null), AppAccent.blue);
    expect(AppAccent.fromName('magenta'), AppAccent.blue);
    expect(AppAccent.fromName('teal'), AppAccent.teal);
  });

  test(
    'настройки без поля цвета читаются, цвет переживает перезапуск',
    () async {
      final dir = await Directory.systemTemp.createTemp('accent_');
      var storage = StorageService(hiveDirectoryPathOverride: dir.path);
      await storage.init();
      // Запись прежней версии: поля 0..7.
      Hive.registerAdapter(_NoAccentAdapter(), override: true);
      await storage.saveUserSettings(
        UserSettings(
          serviceType: ServiceType.regularPioneer,
          standWebsiteUrl: 'url',
          standUsername: 'user',
          standPassword: 'pass',
          standSession: 'session',
          standDisplayName: 'name',
          standPendingVerifier: 'verifier',
          standPendingSince: DateTime(2026, 1, 2),
        ),
      );
      await Hive.close();
      Hive.registerAdapter(UserSettingsAdapter(), override: true);

      Future<SettingsProvider> reopen() async {
        await Hive.close();
        storage = StorageService(hiveDirectoryPathOverride: dir.path);
        await storage.init();
        return SettingsProvider(storage);
      }

      var provider = await reopen();
      expect(provider.accent, AppAccent.blue);
      await provider.updateAccent(AppAccent.orange);
      provider = await reopen();

      final s = provider.settings;
      expect(provider.accent, AppAccent.orange);
      expect(s.serviceType, ServiceType.regularPioneer);
      expect(s.standWebsiteUrl, 'url');
      expect(s.standUsername, 'user');
      expect(s.standPassword, 'pass');
      expect(s.standSession, 'session');
      expect(s.standDisplayName, 'name');
      expect(s.standPendingVerifier, 'verifier');
      expect(s.standPendingSince, DateTime(2026, 1, 2));
      await Hive.close();
    },
  );

  testWidgets('нажатие на кружок сразу меняет тему и сохраняется', (
    tester,
  ) async {
    final storage = (await tester.runAsync(() async {
      final dir = await Directory.systemTemp.createTemp('accent_ui_');
      final storage = StorageService(hiveDirectoryPathOverride: dir.path);
      await storage.init();
      return storage;
    }))!;
    final settings = SettingsProvider(storage);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('home_widget/updates'),
      (_) async => null,
    );
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider.value(value: storage),
          ChangeNotifierProvider(create: (_) => HoursProvider(storage)),
          ChangeNotifierProvider(create: (_) => VisitsProvider(storage)),
          ChangeNotifierProvider(create: (_) => ExaminationsProvider(storage)),
          ChangeNotifierProvider(create: (_) => TerritoriesProvider(storage)),
          ChangeNotifierProvider.value(value: settings),
          ChangeNotifierProvider(create: (_) => VisitRecordsProvider(storage)),
          ChangeNotifierProvider(
            create: (_) => TerritoryRecordsProvider(storage),
          ),
          ChangeNotifierProvider(
            create: (_) => TerritoryHousesProvider(storage),
          ),
          ChangeNotifierProvider(create: (_) => StandBookingsProvider()),
          ChangeNotifierProvider(
            create: (context) => StandAuthProvider(settings, context.read()),
          ),
        ],
        child: const MyApp(),
      ),
    );
    await tester.pumpAndSettle();
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: AccentSection()),
      ),
    );
    await tester.pumpAndSettle();

    final swatch = find.byKey(const ValueKey(AppAccent.green));
    expect(tester.getSize(swatch).shortestSide, greaterThanOrEqualTo(48));
    await tester.runAsync(() async {
      await tester.tap(swatch);
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();

    // Открытый экран остался на месте и перекрасился.
    expect(
      Theme.of(tester.element(find.byType(AccentSection))).colorScheme.primary,
      buildAppTheme(Brightness.light, AppAccent.green).colorScheme.primary,
    );
    expect(storage.getUserSettings().accentColor, 'green');
    expect(find.text('Зелёный'), findsOneWidget);
    expect(
      tester.getSemantics(swatch),
      isSemantics(label: 'Зелёный', isSelected: true, isButton: true),
    );
    await tester.runAsync(Hive.close);
  });
}

/// Пишет настройки так, как до появления accentColor.
class _NoAccentAdapter extends TypeAdapter<UserSettings> {
  @override
  final int typeId = 5;

  @override
  UserSettings read(BinaryReader reader) => throw UnimplementedError();

  @override
  void write(BinaryWriter writer, UserSettings s) {
    final fields = <Object?>[
      s.serviceType,
      s.standWebsiteUrl,
      s.standUsername,
      s.standPassword,
      s.standSession,
      s.standDisplayName,
      s.standPendingVerifier,
      s.standPendingSince,
    ];
    writer.writeByte(fields.length);
    for (var i = 0; i < fields.length; i++) {
      writer
        ..writeByte(i)
        ..write(fields[i]);
    }
  }
}
