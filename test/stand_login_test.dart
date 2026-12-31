import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:e_stand_assistant/providers/settings_provider.dart';
import 'package:e_stand_assistant/providers/stand_auth_provider.dart';
import 'package:e_stand_assistant/providers/stand_bookings_provider.dart';
import 'package:e_stand_assistant/screens/settings/settings_screen.dart';
import 'package:e_stand_assistant/services/storage_service.dart';
import 'package:e_stand_assistant/utils/stand_links.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

class _Launcher extends UrlLauncherPlatform {
  final urls = <Uri>[];
  final modes = <PreferredLaunchMode>[];
  bool customTabs = true;
  int closed = 0;
  // Ответ на tg: — false или исключение, если Telegram не установлен.
  Future<bool> Function() telegram = () async => true;

  @override
  get linkDelegate => null;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    urls.add(Uri.parse(url));
    modes.add(options.mode);
    return url.startsWith('tg:') ? telegram() : true;
  }

  @override
  Future<bool> supportsMode(PreferredLaunchMode mode) async => customTabs;

  @override
  Future<bool> supportsCloseForMode(PreferredLaunchMode mode) async => true;

  @override
  Future<void> closeWebView() async => closed++;
}

void main() {
  late Directory tempDir;
  late StorageService storage;
  late SettingsProvider settings;
  late StandBookingsProvider bookings;
  late StandAuthProvider auth;
  late MockClient client;
  late _Launcher launcher;
  late List<http.Request> requests;
  late http.Response Function(http.Request) server;
  late List<http.Request> crossapp;
  late Future<http.Response> Function() telegram;

  http.Response json(Object body, [int status = 200]) =>
      http.Response.bytes(utf8.encode(jsonEncode(body)), status);

  http.Response ok(http.Request r) => r.url.path.endsWith('app-token/')
      ? json({'status': 'success', 'session': 's1', 'name': 'Анна'})
      : json({'status': 'success', 'bookings': []});

  Future<void> open() async {
    storage = StorageService(hiveDirectoryPathOverride: tempDir.path);
    await storage.init();
    client = MockClient((request) async {
      if (request.url.host == 'oauth.telegram.org') {
        crossapp.add(request);
        return telegram();
      }
      requests.add(request);
      return server(request);
    });
    settings = SettingsProvider(storage);
    bookings = StandBookingsProvider(client: client);
    auth = StandAuthProvider(settings, bookings, client: client);
  }

  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    StandLinks.listen();
  });

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('stand_login_test_');
    requests = [];
    server = ok;
    crossapp = [];
    telegram = () async => json({'error': 'Invalid redirect_uri'});
    UrlLauncherPlatform.instance = launcher = _Launcher();
  });

  tearDown(() async {
    await Hive.close();
    await tempDir.delete(recursive: true);
  });

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 100));

  Future<void> link(String query) async {
    await WidgetsBinding.instance.handlePushRoute(
      'timeserve://stand-login?$query',
    );
    await settle();
  }

  Future<void> signInWithPassword() async {
    settings.settings
      ..standWebsiteUrl = 'https://e-stand.md'
      ..standUsername = 'user'
      ..standPassword = 'pw';
    await storage.saveUserSettings(settings.settings);
  }

  Future<void> signInWithSession() => settings.saveStandSession(
    websiteUrl: 'https://e-stand.md',
    session: 's1',
    name: 'A',
  );

  group('provider', () {
    setUp(open);
    tearDown(() => auth.dispose());

    test('challenge, exchange, password wiped, bookings', () async {
      await signInWithPassword();
      await auth.login();

      final url = launcher.urls.single;
      expect(url.origin + url.path, 'https://e-stand.md/auth/telegram/start/');
      expect(launcher.modes.single, PreferredLaunchMode.inAppBrowserView);
      final verifier = settings.settings.standPendingVerifier!;
      expect(verifier, matches(r'^[A-Za-z0-9_-]{43}$'));
      expect(
        url.queryParameters['app'],
        base64UrlEncode(
          sha256.convert(ascii.encode(verifier)).bytes,
        ).replaceAll('=', ''),
      );

      await link('code=c1');
      expect(requests.first.url.path, '/auth/telegram/app-token/');
      expect(requests.first.bodyFields, {'code': 'c1', 'verifier': verifier});
      expect(launcher.closed, 1);
      final saved = storage.getUserSettings();
      expect(saved.standSession, 's1');
      expect(saved.standDisplayName, 'Анна');
      expect(saved.standUsername, isNull);
      expect(saved.standPassword, isNull);
      expect(saved.standPendingVerifier, isNull);
      final list = requests.last;
      expect(list.url.toString(), 'https://e-stand.md/slots/api/my-bookings/');
      expect(list.headers['Cookie'], 'sessionid=s1');
      expect(list.headers.containsKey('Authorization'), isFalse);
      expect(list.followRedirects, isFalse);

      // Та же ссылка второй раз ничего не делает.
      await link('code=c1');
      expect(requests, hasLength(2));
    });

    const tg = 'tg://resolve?domain=oauth&startapp=t1';
    String challenge() => base64UrlEncode(
      sha256
          .convert(ascii.encode(settings.settings.standPendingVerifier!))
          .bytes,
    ).replaceAll('=', '');

    test('Telegram opens directly and its code is exchanged', () async {
      telegram = () async => json({'url': tg});
      await auth.login();

      final request = crossapp.single;
      expect(request.method, 'GET');
      expect(request.headers['Accept'], 'application/json');
      expect(request.headers['User-Agent'], contains('Android'));
      expect(
        request.url.origin + request.url.path,
        'https://oauth.telegram.org/crossapp',
      );
      expect(request.url.queryParameters, {
        'client_id': '8269307575',
        'response_type': 'code',
        'scope': 'openid profile',
        'redirect_uri': 'timeserve://stand-login',
        'code_challenge': challenge(),
        'code_challenge_method': 'S256',
        'android_sdk': '1',
      });
      expect(launcher.urls, [Uri.parse(tg)]);
      expect(launcher.modes.single, PreferredLaunchMode.externalApplication);
      expect(auth.state, StandLoginState.waiting);

      final verifier = settings.settings.standPendingVerifier!;
      await link('code=t1');
      expect(requests.first.bodyFields, {'code': 't1', 'verifier': verifier});
      expect(settings.settings.standSession, 's1');
    });

    test('iOS asks with ios_sdk', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      await auth.login();
      expect(crossapp.single.url.queryParameters['ios_sdk'], '1');
      expect(
        crossapp.single.url.queryParameters.containsKey('android_sdk'),
        isFalse,
      );
    });

    test('without Telegram the browser gets the same challenge', () async {
      Future<void> check(String reason, {int opened = 1}) async {
        launcher.urls.clear();
        await auth.login();
        expect(launcher.urls, hasLength(opened), reason: reason);
        final url = launcher.urls.last;
        expect(url.path, '/auth/telegram/start/', reason: reason);
        expect(url.queryParameters['app'], challenge(), reason: reason);
        expect(auth.state, StandLoginState.waiting, reason: reason);
        expect(auth.error, isNull, reason: reason);
      }

      await check('error answer');
      telegram = () async => json({'url': 'https://example.com/'});
      await check('not a tg url');
      telegram = () async => json({'url': tg}, 500);
      await check('status');
      telegram = () async => http.Response('<html>', 200);
      await check('not json');
      telegram = () async => throw http.ClientException('offline');
      await check('offline');
      telegram = () => Completer<http.Response>().future;
      await check('timeout');
      telegram = () async => json({'url': tg});
      launcher.telegram = () async => false;
      await check('not installed', opened: 2);
      launcher.telegram = () async => throw Exception('no handler');
      await check('launch throws', opened: 2);
    });

    test('the browser can be forced', () async {
      await auth.login(browser: true);
      expect(crossapp, isEmpty);
      expect(launcher.urls.single.path, '/auth/telegram/start/');
    });

    test('cancel while Telegram is asked opens nothing', () async {
      for (final answer in [
        json({'url': tg}),
        json({'error': 'x'}),
      ]) {
        final response = Completer<http.Response>();
        telegram = () => response.future;
        final login = auth.login();
        await settle();
        await auth.cancel();
        response.complete(answer);
        await login;
        expect(launcher.urls, isEmpty);
        expect(auth.state, StandLoginState.idle);
      }
    });

    test('a refusal in Telegram', () async {
      telegram = () async => json({'url': tg});
      await auth.login();
      await link('error=access_denied&error_description=no');
      expect(auth.error, 'Вход отменён.');
      await auth.login();
      await link('error=server_error');
      expect(auth.error, contains('Не удалось войти'));
    });

    test('without custom tabs the external browser is used', () async {
      launcher.customTabs = false;
      await auth.login();
      expect(launcher.modes.single, PreferredLaunchMode.externalApplication);
    });

    test('links without a fresh pending verifier are ignored', () async {
      await link('code=c1');
      await auth.login();
      await auth.cancel();
      await link('code=c1');
      expect(requests, isEmpty);
      expect(auth.error, isNull);

      await auth.login();
      settings.settings.standPendingSince = DateTime.now().subtract(
        const Duration(minutes: 16),
      );
      await link('code=c1');
      expect(requests, isEmpty);
      expect(auth.state, StandLoginState.idle);
    });

    test('every refusal is shown and the verifier is spent', () async {
      final seen = <String>{};
      for (final code in [
        'no_account',
        'inactive',
        'no_access',
        'cancelled',
        'failed',
      ]) {
        await auth.login();
        await link('error=$code');
        seen.add(auth.error!);
        expect(settings.settings.standPendingVerifier, isNull);
      }
      expect(seen, hasLength(5));
      expect(requests, isEmpty);

      for (final (code, status) in [
        ('expired', 400),
        ('inactive', 403),
        ('no_access', 403),
      ]) {
        server = (_) => json({'status': 'error', 'code': code}, status);
        await auth.login();
        await link('code=c');
        expect(auth.error, isNotNull, reason: code);
        expect(auth.state, StandLoginState.idle);
      }
      server = (_) => throw http.ClientException('offline');
      await auth.login();
      await link('code=c');
      expect(auth.error, contains('Нет соединения'));
      expect(settings.settings.isSignedInToStand, isFalse);
    });

    test('a link that started the app reaches the new provider', () async {
      await auth.login();
      auth.dispose();
      await WidgetsBinding.instance.handlePushRoute(
        'timeserve://stand-login?code=c1',
      );
      auth = StandAuthProvider(settings, bookings, client: client);
      await settle();
      expect(settings.settings.standSession, 's1');
    });

    test('401 ends the session', () async {
      await signInWithSession();
      server = (_) => json({}, 401);
      await bookings.fetchBookings(settings);
      expect(storage.getUserSettings().standSession, isNull);
      expect(bookings.sessionExpired, isTrue);
    });

    test('a saved password still works through Basic', () async {
      await signInWithPassword();
      await bookings.fetchBookings(settings);
      expect(
        requests.single.headers['Authorization'],
        'Basic ${base64Encode(utf8.encode('user:pw'))}',
      );
      server = (_) => json({}, 401);
      await bookings.fetchBookings(settings);
      expect(settings.settings.standPassword, 'pw');
    });

    test('logout clears the device even offline', () async {
      await signInWithSession();
      server = (_) => throw http.ClientException('offline');
      await auth.logout();
      final request = requests.single;
      expect(request.url.path, '/auth/telegram/app-logout/');
      expect(request.headers['Cookie'], 'sessionid=s1');
      expect(request.headers['X-App'], 'timeserve');
      expect(storage.getUserSettings().isSignedInToStand, isFalse);
    });
  });

  testWidgets('settings: signed out, waiting, error, signed in', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 4000);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2.5;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    Future<void> io(Future<void> Function() action) async {
      await tester.runAsync(() async {
        await action();
        await settle();
      });
      await tester.pump();
      expect(tester.takeException(), isNull);
    }

    await io(open);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider.value(value: storage),
          ChangeNotifierProvider.value(value: settings),
          ChangeNotifierProvider.value(value: bookings),
          ChangeNotifierProvider.value(value: auth),
        ],
        child: const MaterialApp(home: SettingsScreen()),
      ),
    );

    await io(() => tester.tap(find.text('Войти через Telegram')));
    expect(find.text('Ждём подтверждения в Telegram…'), findsOneWidget);
    expect(find.text('Открыть снова'), findsOneWidget);
    await io(() => tester.tap(find.text('Войти через браузер')));
    await io(() => tester.tap(find.text('Отмена')));

    await io(() => tester.tap(find.text('Войти через Telegram')));
    await io(() => link('error=no_account'));
    expect(find.textContaining('не связан с аккаунтом'), findsOneWidget);

    await io(() => tester.tap(find.text('Войти через Telegram')));
    await io(() => link('code=c1'));
    expect(find.text('Выполнен вход'), findsOneWidget);
    expect(find.text('Анна'), findsOneWidget);
    expect(find.text('Выйти'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    auth.dispose();
  });

  testWidgets('the app opened by the link reports no route error', (
    tester,
  ) async {
    tester.platformDispatcher.defaultRouteNameTestValue =
        'timeserve://stand-login?code=c1';
    addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
    await tester.pumpWidget(const MaterialApp(home: Text('home')));
    expect(tester.takeException(), isNull);
    expect(find.text('home'), findsOneWidget);
  });
}
