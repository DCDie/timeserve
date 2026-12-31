import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import '../utils/stand_links.dart';
import 'settings_provider.dart';
import 'stand_bookings_provider.dart';

enum StandLoginState { idle, waiting, exchanging }

/// Другой адрес — только для проверки:
/// `--dart-define=TELEGRAM_OAUTH_URL=...`.
const _telegramBaseUrl = String.fromEnvironment(
  'TELEGRAM_OAUTH_URL',
  defaultValue: 'https://oauth.telegram.org',
);

/// Вход в стенд через Telegram (PKCE): Telegram или браузер возвращает
/// одноразовый код, а сессию за него дают только тому, кто знает verifier.
class StandAuthProvider with ChangeNotifier {
  StandAuthProvider(this._settings, this._bookings, {http.Client? client})
      : _client = client ?? http.Client() {
    StandLinks.pending.addListener(_takeLink);
    _takeLink();
  }

  static const _pendingLifetime = Duration(minutes: 15);
  static const _timeout = Duration(seconds: 15);

  static const _errors = {
    'no_account':
        'Этот Telegram не связан с аккаунтом стенда. Обратитесь к администратору стенда.',
    'inactive':
        'Эта учётная запись стенда отключена. Обратитесь к администратору стенда.',
    'no_access':
        'У вашей учётной записи нет доступа к стендам. Обратитесь к администратору стенда.',
    'cancelled': 'Вход отменён.',
    'expired': 'Время для входа истекло. Попробуйте ещё раз.',
    'failed': 'Не удалось войти через Telegram. Попробуйте ещё раз.',
  };
  static const _networkError =
      'Нет соединения с сайтом стенда. Проверьте интернет и повторите.';

  final SettingsProvider _settings;
  final StandBookingsProvider _bookings;
  final http.Client _client;

  StandLoginState _state = StandLoginState.idle;
  String? _error;
  // Отличает нынешнюю попытку от прежней, которая ещё что-то открывает.
  int _attempt = 0;

  StandLoginState get state => _state;
  String? get error => _error;

  /// Сначала прямо в приложение Telegram, без браузера; [browser] — сразу на
  /// страницу входа.
  Future<void> login({bool browser = false}) async {
    final attempt = ++_attempt;
    final random = Random.secure();
    final verifier = _base64Url(List.generate(32, (_) => random.nextInt(256)));
    final challenge = _base64Url(sha256.convert(ascii.encode(verifier)).bytes);
    _set(StandLoginState.waiting);
    try {
      await _settings.savePendingStandLogin(verifier);
      if (!browser && await _openTelegram(challenge, attempt)) return;
      if (attempt != _attempt) return;
      final url = Uri.parse(
        '$standBaseUrl/auth/telegram/start/?app=$challenge',
      );
      // Вкладка внутри приложения: Apple не любит, когда для входа уводят в Safari.
      final mode = await supportsLaunchMode(LaunchMode.inAppBrowserView)
          ? LaunchMode.inAppBrowserView
          : LaunchMode.externalApplication;
      // false — вкладку закрыли раньше, чем страница загрузилась.
      if (!await launchUrl(url, mode: mode) && attempt == _attempt) {
        _set(StandLoginState.idle);
      }
    } catch (e) {
      debugPrint('Stand login page error: $e');
      if (attempt == _attempt) {
        _set(
          StandLoginState.idle,
          'Не удалось открыть страницу входа. Проверьте интернет и повторите.',
        );
      }
    }
  }

  /// false — Telegram не открыт, нужен вход через браузер.
  Future<bool> _openTelegram(String challenge, int attempt) async {
    final ios = defaultTargetPlatform == TargetPlatform.iOS;
    try {
      final response = await _client.get(
        Uri.parse('$_telegramBaseUrl/crossapp').replace(queryParameters: {
          // Открытый id бота e-stand.
          'client_id': '8269307575',
          'response_type': 'code',
          'scope': 'openid profile',
          'redirect_uri': 'timeserve://stand-login',
          'code_challenge': challenge,
          'code_challenge_method': 'S256',
          ios ? 'ios_sdk' : 'android_sdk': '1',
        }),
        headers: {
          'Accept': 'application/json',
          // Telegram показывает систему в запросе входа, иначе «Unknown OS».
          'User-Agent': ios
              ? 'TimeServe (iPhone; CPU iPhone OS like Mac OS X)'
              : 'TimeServe (Linux; Android)',
        },
      ).timeout(const Duration(seconds: 5));
      final data = jsonDecode(response.body);
      final url = data is Map ? Uri.tryParse('${data['url']}') : null;
      // Ошибки (например, незарегистрированный redirect_uri) приходят с 200.
      if (response.statusCode != 200 || url == null || url.scheme != 'tg') {
        return false;
      }
      if (attempt != _attempt) return false;
      // false или исключение — Telegram не установлен.
      return await launchUrl(url, mode: LaunchMode.externalApplication);
    } catch (e) {
      debugPrint('Stand Telegram app error: $e');
      return false;
    }
  }

  Future<void> cancel() async {
    _attempt++;
    _set(StandLoginState.idle);
    await _settings.clearPendingStandLogin();
  }

  void _takeLink() {
    final uri = StandLinks.pending.value;
    if (uri == null) return;
    StandLinks.pending.value = null;
    unawaited(_finish(uri));
  }

  Future<void> _finish(Uri uri) async {
    final verifier = _settings.settings.standPendingVerifier;
    final since = _settings.settings.standPendingSince;
    if (verifier == null) return;
    _attempt++;
    // Verifier одноразовый: стирается до первого await, вторая ссылка не пройдёт.
    final cleared = _settings.clearPendingStandLogin();
    if (since == null || DateTime.now().difference(since) > _pendingLifetime) {
      _set(StandLoginState.idle, _errors['expired']);
      return;
    }
    _set(StandLoginState.exchanging);
    try {
      await cleared;
      await _closeBrowser();
      final code = uri.queryParameters['code'];
      if (code == null) {
        final error = uri.queryParameters['error'];
        _set(
          StandLoginState.idle,
          // access_denied — отказ в самом Telegram.
          _errors[error == 'access_denied' ? 'cancelled' : error] ??
              _errors['failed'],
        );
        return;
      }
      final response = await _client.post(
        Uri.parse('$standBaseUrl/auth/telegram/app-token/'),
        body: {'code': code, 'verifier': verifier},
      ).timeout(_timeout);
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      final session = data is Map ? data['session'] : null;
      if (response.statusCode != 200 || session is! String || session.isEmpty) {
        _set(
          StandLoginState.idle,
          _errors[data is Map ? data['code'] : null] ?? _errors['failed'],
        );
        return;
      }
      await _settings.saveStandSession(
        websiteUrl: standBaseUrl,
        session: session,
        name: '${(data as Map)['name'] ?? ''}',
      );
      _set(StandLoginState.idle);
      _bookings.clearBookings();
      await _bookings.fetchBookings(_settings);
    } on FormatException {
      _set(StandLoginState.idle, _errors['failed']);
    } catch (e) {
      debugPrint('Stand login error: $e');
      _set(StandLoginState.idle, _networkError);
    }
  }

  /// Локально выходим всегда, сервер извещаем, если получится.
  Future<void> logout() async {
    final session = _settings.settings.standSession;
    _attempt++;
    _set(StandLoginState.idle);
    _settings.clearStandCredentials();
    _bookings.clearBookings();
    if (session == null) return;
    try {
      await _client.post(
        Uri.parse('$standBaseUrl/auth/telegram/app-logout/'),
        headers: {'Cookie': 'sessionid=$session', 'X-App': 'timeserve'},
      ).timeout(_timeout);
    } catch (e) {
      debugPrint('Stand logout error: $e');
    }
  }

  Future<void> _closeBrowser() async {
    try {
      // На Android вкладку уже закрыл AuthRedirectActivity.
      if (await supportsCloseForLaunchMode(LaunchMode.inAppBrowserView)) {
        await closeInAppWebView();
      }
    } catch (e) {
      debugPrint('Stand browser close error: $e');
    }
  }

  void _set(StandLoginState state, [String? error]) {
    _state = state;
    _error = error;
    notifyListeners();
  }

  static String _base64Url(List<int> bytes) =>
      base64UrlEncode(bytes).replaceAll('=', '');

  @override
  void dispose() {
    StandLinks.pending.removeListener(_takeLink);
    super.dispose();
  }
}
