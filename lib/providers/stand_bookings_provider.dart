import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../models/stand_booking.dart';
import '../providers/settings_provider.dart';

/// Адрес для входа через Telegram. Другой — только для проверки:
/// `--dart-define=STAND_URL=...`.
const standBaseUrl = String.fromEnvironment(
  'STAND_URL',
  defaultValue: 'https://e-stand.md',
);

class StandBookingsProvider with ChangeNotifier {
  static const sessionExpiredMessage =
      'Вход в стенд устарел. Войдите снова через Telegram';

  StandBookingsProvider({http.Client? client})
      : _client = client ?? http.Client();

  final http.Client _client;
  List<StandBooking> _bookings = [];
  bool _isLoading = false;
  String? _error;
  DateTime? _lastFetchTime;

  List<StandBooking> get bookings => _bookings;
  bool get isLoading => _isLoading;
  String? get error => _error;
  bool get sessionExpired => _error == sessionExpiredMessage;
  DateTime? get lastFetchTime => _lastFetchTime;

  bool get hasBookings => _bookings.isNotEmpty;
  List<StandBooking> get upcomingBookings {
    final now = DateTime.now();
    return _bookings.where((booking) {
      try {
        final bookingDate = DateTime.parse(booking.date);
        final bookingDateTime = DateTime(
          bookingDate.year,
          bookingDate.month,
          bookingDate.day,
          booking.hour,
        );
        return bookingDateTime.isAfter(now) && !booking.isPast;
      } catch (e) {
        return false;
      }
    }).toList();
  }

  Future<void> fetchBookings(SettingsProvider settingsProvider) async {
    final settings = settingsProvider.settings;
    
    // Сессия отправляется только на адрес входа, что бы ни было сохранено.
    final session = settings.standSession;
    final website = session != null ? standBaseUrl : settings.standWebsiteUrl;

    if (website == null || website.isEmpty || !settings.isSignedInToStand) {
      _error = 'Не настроен аккаунт стенда';
      _bookings = [];
      _lastFetchTime = DateTime.now(); // Устанавливаем время, чтобы не повторять попытки
      notifyListeners();
      return;
    }

    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      // Normalize URL - remove all spaces, trailing slashes, and ensure it's a valid URL
      String baseUrl = website.trim().replaceAll(RegExp(r'\s+'), '');
      
      // Remove trailing slash
      if (baseUrl.endsWith('/')) {
        baseUrl = baseUrl.substring(0, baseUrl.length - 1);
      }
      
      // Ensure URL starts with http:// or https://
      if (!baseUrl.startsWith('http://') && !baseUrl.startsWith('https://')) {
        baseUrl = 'https://$baseUrl';
      }
      
      // Validate and parse URL
      Uri url;
      try {
        url = Uri.parse('$baseUrl/slots/api/my-bookings/');
        if (!url.hasScheme || !url.hasAuthority) {
          throw FormatException('Неверный формат URL');
        }
      } catch (e) {
        debugPrint('Stand URL error: $e');
        _error = 'Неверный адрес сайта стенда. Проверьте его в настройках.';
        _bookings = [];
        _lastFetchTime = DateTime.now();
        _isLoading = false;
        notifyListeners();
        return;
      }

      final request = http.Request('GET', url)
        ..headers['Accept'] = 'application/json';
      if (session != null) {
        request.headers['Cookie'] = 'sessionid=$session';
        // Перенаправление унесло бы cookie на другой адрес.
        request.followRedirects = false;
      } else {
        // Create Basic Auth header
        final credentials = base64Encode(
          utf8.encode('${settings.standUsername}:${settings.standPassword}'),
        );
        request.headers['Authorization'] = 'Basic $credentials';
      }

      final response = await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(
        const Duration(seconds: 15),
        onTimeout: () {
          throw Exception('Превышено время ожидания. Проверьте интернет-соединение.');
        },
      );

      if (response.statusCode == 200) {
        final data = json.decode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
        
        if (data['status'] == 'success') {
          final bookingsList = data['bookings'] as List<dynamic>;
          _bookings = bookingsList
              .map((b) => StandBooking.fromJson(b as Map<String, dynamic>))
              .toList();
          _lastFetchTime = DateTime.now();
          _error = null;
        } else {
          _error = data['message'] as String? ?? 'Ошибка при получении данных';
          _bookings = [];
          _lastFetchTime = DateTime.now(); // Устанавливаем время даже при ошибке
        }
      } else if (response.statusCode == 401) {
        _error = 'Неверные учетные данные';
        // Пока шёл запрос, могли выйти или войти заново: чужую сессию не трогаем.
        if (session != null && settings.standSession == session) {
          _error = sessionExpiredMessage;
          settingsProvider.clearStandCredentials();
        }
        _bookings = [];
        _lastFetchTime = DateTime.now(); // Устанавливаем время даже при ошибке
      } else {
        _error = 'Ошибка сервера: ${response.statusCode}';
        _bookings = [];
        _lastFetchTime = DateTime.now(); // Устанавливаем время даже при ошибке
      }
    } on SocketException catch (e) {
      // Handle network/DNS errors
      if (e.message.contains('Failed host lookup') || e.message.contains('No address associated')) {
        _error = 'Не удается найти сервер. Проверьте:\n'
            '1. Интернет-соединение\n'
            '2. Правильность адреса сайта\n'
            '3. Доступность сайта e-stand.md';
      } else {
        debugPrint('Stand network error: $e');
        _error = 'Нет соединения. Проверьте интернет и повторите.';
      }
      _bookings = [];
      _lastFetchTime = DateTime.now();
    } on FormatException catch (e) {
      debugPrint('Stand format error: $e');
      _error = 'Сайт вернул непонятный ответ. Проверьте его адрес в настройках.';
      _bookings = [];
      _lastFetchTime = DateTime.now();
    } on Exception catch (e) {
      debugPrint('Stand request error: $e');
      _error = 'Не удалось связаться с сайтом. Проверьте интернет и повторите.';
      _bookings = [];
      _lastFetchTime = DateTime.now();
    } catch (e) {
      debugPrint('Stand unknown error: $e');
      _error = 'Не удалось загрузить записи. Повторите позже.';
      _bookings = [];
      _lastFetchTime = DateTime.now();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void clearBookings() {
    _bookings = [];
    _error = null;
    _lastFetchTime = null;
    notifyListeners();
  }

  void resetFetchTime() {
    _lastFetchTime = null;
    notifyListeners();
  }
}
