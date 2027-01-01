import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:home_widget/home_widget.dart';
import 'package:provider/provider.dart';

import 'providers/examinations_provider.dart';
import 'providers/hours_provider.dart';
import 'providers/settings_provider.dart';
import 'providers/stand_auth_provider.dart';
import 'providers/stand_bookings_provider.dart';
import 'providers/territories_provider.dart';
import 'providers/territory_houses_provider.dart';
import 'providers/territory_records_provider.dart';
import 'providers/visit_records_provider.dart';
import 'providers/visits_provider.dart';
import 'screens/home/home_screen.dart';
import 'services/storage_service.dart';
import 'services/watch_sync.dart';
import 'utils/app_accent.dart';
import 'utils/stand_links.dart';
import 'utils/status_colors.dart';
import 'utils/widget_launcher.dart';
import 'widgets/ios_glass.dart';

/// Extracts the action name from a `homewidget://<action>` deep-link URI.
/// Dart's [Uri] parser is RFC-compliant — it usually puts the segment after
/// `://` in [Uri.host], but on some Android versions or with certain
/// characters the segment ends up in [Uri.path] or the URI is not parsed
/// at all. Try every reasonable place before giving up.
String? _extractWidgetAction(Uri? uri) {
  if (uri == null) return null;
  if (uri.host.isNotEmpty) return uri.host;
  final pathAction = uri.path.replaceAll('/', '').trim();
  if (pathAction.isNotEmpty) return pathAction;
  final raw = uri.toString();
  const prefix = 'homewidget://';
  if (raw.startsWith(prefix)) {
    return raw.substring(prefix.length).replaceAll('/', '').trim();
  }
  return null;
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // До первого await: иначе ссылка входа, пришедшая во время запуска, пропадёт.
  StandLinks.listen();

  final storageService = StorageService();
  StorageInitializationException? startupStorageError;
  try {
    await storageService.init();
  } on StorageInitializationException catch (e) {
    startupStorageError = e;
  } catch (e, stackTrace) {
    startupStorageError = StorageUnknownInitializationException(
      message: 'Unexpected startup storage error',
      cause: e,
      originalStackTrace: stackTrace,
    );
  }

  // Capture a home-screen widget launch synchronously before runApp so
  // HomeScreen sees the pending action on its first frame.
  try {
    final initialUri = await HomeWidget.initiallyLaunchedFromHomeWidget();
    final action = _extractWidgetAction(initialUri);
    if (action != null && action.isNotEmpty) {
      WidgetLauncher.setAction(action);
    }
  } catch (_) {
    // home_widget is Android-only; ignore on unsupported platforms.
  }

  runApp(
    startupStorageError == null
        ? MultiProvider(
            providers: [
              Provider.value(value: storageService),
              ChangeNotifierProvider(
                create: (_) => HoursProvider(storageService),
              ),
              ChangeNotifierProvider(
                create: (_) => VisitsProvider(storageService),
              ),
              ChangeNotifierProvider(
                create: (_) => ExaminationsProvider(storageService),
              ),
              ChangeNotifierProvider(
                create: (_) => TerritoriesProvider(storageService),
              ),
              ChangeNotifierProvider(
                create: (_) => SettingsProvider(storageService),
              ),
              ChangeNotifierProvider(
                create: (_) => VisitRecordsProvider(storageService),
              ),
              ChangeNotifierProvider(
                create: (_) => TerritoryRecordsProvider(storageService),
              ),
              ChangeNotifierProvider(
                create: (_) => TerritoryHousesProvider(storageService),
              ),
              Provider(
                lazy: false,
                create: (context) => WatchSync(
                  storageService,
                  context.read<HoursProvider>(),
                  context.read<VisitsProvider>(),
                  context.read<SettingsProvider>(),
                )..start(),
                dispose: (_, sync) => sync.dispose(),
              ),
              ChangeNotifierProvider(create: (_) => StandBookingsProvider()),
              ChangeNotifierProvider(
                lazy: false,
                create: (context) => StandAuthProvider(
                  context.read<SettingsProvider>(),
                  context.read<StandBookingsProvider>(),
                ),
              ),
            ],
            child: const MyApp(),
          )
        : StorageInitializationErrorApp(error: startupStorageError),
  );
}

const _expressive = StyleVariant.material3Expressive;

ThemeData buildAppTheme(
  Brightness brightness, [
  AppAccent accent = AppAccent.blue,
]) {
  var colorScheme = accent.scheme(brightness);
  final ios = isIos;
  final dark = brightness == Brightness.dark;
  if (ios) {
    final card = Color(dark ? 0xFF1C1C1E : 0xFFFFFFFF);
    final nested = Color(dark ? 0xFF2C2C2E : 0xFFFFFFFF);
    colorScheme = colorScheme.copyWith(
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
  }
  final typography = Typography.material2025(
    platform: defaultTargetPlatform,
    colorScheme: colorScheme,
  );
  // Заливка главных кнопок и выбранных чипов iOS.
  final fill = dark ? accent.iosDarkFill : colorScheme.primary;
  final onFill = dark ? Colors.white : colorScheme.onPrimary;
  return ThemeData(
    colorScheme: colorScheme,
    scaffoldBackgroundColor: ios ? Color(dark ? 0xFF000000 : 0xFFF2F2F7) : null,
    splashFactory: ios ? NoSplash.splashFactory : null,
    dividerTheme: ios ? const DividerThemeData(thickness: 0.5) : null,
    useMaterial3: true,
    typography: ios
        // У SF своя разрядка, не как у Roboto.
        ? typography.copyWith(englishLike: _sfText(typography.englishLike))
        : typography,
    // Material 3 Expressive пока включается по одному компоненту.
    // В тёмной теме iOS кнопка темнее акцента: белый на 4AA3FF не читается.
    filledButtonTheme: FilledButtonThemeData(
      variant: _expressive,
      style: ios
          ? FilledButton.styleFrom(
              minimumSize: const Size(64, 50),
              shape: const StadiumBorder(),
              backgroundColor: dark ? accent.iosDarkFill : null,
              foregroundColor: dark ? Colors.white : null,
            )
          : null,
    ),
    outlinedButtonTheme: const OutlinedButtonThemeData(variant: _expressive),
    textButtonTheme: const TextButtonThemeData(variant: _expressive),
    iconButtonTheme: const IconButtonThemeData(variant: _expressive),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      variant: _expressive,
    ),
    appBarTheme: AppBarTheme(
      centerTitle: false,
      toolbarHeight: 64,
      backgroundColor: WidgetStateColor.resolveWith(
        (states) => states.contains(WidgetState.scrolledUnder)
            ? colorScheme.surfaceContainer
            : colorScheme.surface,
      ),
      foregroundColor: colorScheme.onSurface,
      scrolledUnderElevation: 0,
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      // Без боковых отступов карточки стоят вровень с полями.
      margin: const EdgeInsets.symmetric(vertical: 4),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ios ? 26 : 12),
      ),
    ),
    // Остального (лист, диалог, вкладки, переключатель, разделители) здесь нет: значения Material 3 по умолчанию совпадают с макетом.
    inputDecorationTheme: ios
        ? _iosInputTheme(colorScheme)
        : InputDecorationTheme(
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
    // На 320 с крупным шрифтом стандартные поля диалога рвут слова.
    dialogTheme: const DialogThemeData(
      insetPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 24),
    ),
    bottomSheetTheme: const BottomSheetThemeData(showDragHandle: true),
    navigationBarTheme: const NavigationBarThemeData(height: 56),
    chipTheme: ios
        ? ChipThemeData(
            showCheckmark: false,
            shape: const StadiumBorder(),
            side: BorderSide.none,
            color: WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.selected)
                  ? fill
                  : colorScheme.surface,
            ),
            labelStyle: typography.black.labelLarge!.copyWith(
              fontSize: 15,
              letterSpacing: sfTracking(15),
              color: WidgetStateColor.resolveWith(
                (states) => states.contains(WidgetState.selected)
                    ? onFill
                    : colorScheme.onSurface,
              ),
            ),
          )
        : const ChipThemeData(showCheckmark: false),
    snackBarTheme: ios
        ? SnackBarThemeData(
            behavior: SnackBarBehavior.floating,
            backgroundColor: colorScheme.surfaceContainerHigh,
            contentTextStyle: typography.black.bodyMedium!.copyWith(
              fontSize: 15,
              letterSpacing: sfTracking(15),
              color: colorScheme.onSurface,
            ),
            actionTextColor: colorScheme.primary,
            closeIconColor: colorScheme.onSurface,
            elevation: 6,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(26),
            ),
          )
        : const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    popupMenuTheme: ios
        ? PopupMenuThemeData(
            color: colorScheme.surfaceContainerHigh,
            elevation: 8,
            shadowColor: Colors.black.withValues(alpha: 0.3),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(26),
            ),
          )
        : null,
    listTileTheme: ListTileThemeData(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      minTileHeight: 56,
      iconColor: ios ? colorScheme.primary : null,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      linearMinHeight: 8,
      borderRadius: BorderRadius.circular(4),
      linearTrackColor: ios
          ? iosGrey(brightness)
          : colorScheme.secondaryContainer,
    ),
  );
}

TextTheme _sfText(TextTheme t) {
  TextStyle? f(TextStyle? s) =>
      s?.copyWith(letterSpacing: sfTracking(s.fontSize!));
  return t.copyWith(
    displayLarge: f(t.displayLarge),
    displayMedium: f(t.displayMedium),
    displaySmall: f(t.displaySmall),
    headlineLarge: f(t.headlineLarge),
    headlineMedium: f(t.headlineMedium),
    headlineSmall: f(t.headlineSmall),
    titleLarge: f(t.titleLarge),
    titleMedium: f(t.titleMedium),
    titleSmall: f(t.titleSmall),
    bodyLarge: f(t.bodyLarge),
    bodyMedium: f(t.bodyMedium),
    bodySmall: f(t.bodySmall),
    labelLarge: f(t.labelLarge),
    labelMedium: f(t.labelMedium),
    labelSmall: f(t.labelSmall),
    displayLargeEmphasized: f(t.displayLargeEmphasized),
    displayMediumEmphasized: f(t.displayMediumEmphasized),
    displaySmallEmphasized: f(t.displaySmallEmphasized),
    headlineLargeEmphasized: f(t.headlineLargeEmphasized),
    headlineMediumEmphasized: f(t.headlineMediumEmphasized),
    headlineSmallEmphasized: f(t.headlineSmallEmphasized),
    titleLargeEmphasized: f(t.titleLargeEmphasized),
    titleMediumEmphasized: f(t.titleMediumEmphasized),
    titleSmallEmphasized: f(t.titleSmallEmphasized),
    bodyLargeEmphasized: f(t.bodyLargeEmphasized),
    bodyMediumEmphasized: f(t.bodyMediumEmphasized),
    bodySmallEmphasized: f(t.bodySmallEmphasized),
    labelLargeEmphasized: f(t.labelLargeEmphasized),
    labelMediumEmphasized: f(t.labelMediumEmphasized),
    labelSmallEmphasized: f(t.labelSmallEmphasized),
  );
}

/// Залитая «пилюля» без обводки; рамка только в фокусе и при ошибке.
InputDecorationTheme _iosInputTheme(ColorScheme colors) {
  _PillBorder border([Color? color, double width = 1]) => _PillBorder(
    borderRadius: BorderRadius.circular(22),
    borderSide: color == null
        ? BorderSide.none
        : BorderSide(color: color, width: width),
  );
  return InputDecorationTheme(
    filled: true,
    fillColor: colors.surface,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    border: border(),
    enabledBorder: border(),
    disabledBorder: border(),
    focusedBorder: border(colors.primary, 2),
    errorBorder: border(colors.error),
    focusedErrorBorder: border(colors.error, 2),
  );
}

/// Рамка со всех сторон, но подпись поля остаётся внутри заливки, а не
/// разрывает контур.
class _PillBorder extends OutlineInputBorder {
  const _PillBorder({super.borderRadius, super.borderSide});

  @override
  bool get isOutline => false;

  // Без gapStart: подпись внутри, рамке незачем рваться.
  @override
  void paint(
    Canvas canvas,
    Rect rect, {
    double? gapStart,
    double gapExtent = 0.0,
    double gapPercentage = 0.0,
    TextDirection? textDirection,
  }) => super.paint(canvas, rect, textDirection: textDirection);

  @override
  _PillBorder copyWith({
    BorderSide? borderSide,
    BorderRadius? borderRadius,
    double? gapPadding,
  }) => _PillBorder(
    borderSide: borderSide ?? this.borderSide,
    borderRadius: borderRadius ?? this.borderRadius,
  );
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  StreamSubscription<Uri?>? _widgetClickSubscription;

  @override
  void initState() {
    super.initState();
    // Listen for widget taps that arrive while the app is already running
    // (warm starts). Cold-start handling was done synchronously in main()
    // before runApp.
    try {
      _widgetClickSubscription = HomeWidget.widgetClicked.listen(
        _handleWidgetLaunch,
      );
    } catch (_) {
      // home_widget is Android-only; ignore on unsupported platforms.
    }
  }

  void _handleWidgetLaunch(Uri? uri) {
    final action = _extractWidgetAction(uri);
    if (action == null || action.isEmpty) return;
    WidgetLauncher.setAction(action);
  }

  @override
  void dispose() {
    _widgetClickSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final accent = context.select<SettingsProvider, AppAccent>((p) => p.accent);
    return MaterialApp(
      title: 'TimeServe',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(Brightness.light, accent),
      darkTheme: buildAppTheme(Brightness.dark, accent),
      themeMode: ThemeMode.system,
      home: const HomeScreen(),
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      supportedLocales: const [Locale('ru', 'RU'), Locale('en', 'US')],
      locale: const Locale('ru', 'RU'),
    );
  }
}

class StorageInitializationErrorApp extends StatelessWidget {
  final StorageInitializationException error;

  const StorageInitializationErrorApp({super.key, required this.error});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'TimeServe',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(Brightness.light),
      darkTheme: buildAppTheme(Brightness.dark),
      themeMode: ThemeMode.system,
      home: Builder(
        builder: (context) => Scaffold(
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.error_outline,
                    size: 56,
                    color: Theme.of(context).colorScheme.error,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    error.userTitle,
                    style: Theme.of(context).textTheme.headlineSmallEmphasized,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    error.userMessage,
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 24),
                  SelectableText(
                    error.toString(),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.mutedText,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
