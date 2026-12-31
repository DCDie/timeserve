import 'package:flutter/widgets.dart';

/// Ссылки `timeserve://stand-login`, которыми Telegram или браузер возвращают в
/// приложение после входа через Telegram. Наблюдатель должен быть добавлен раньше, чем
/// у MaterialApp, иначе тот примет ссылку за маршрут.
class StandLinks with WidgetsBindingObserver {
  StandLinks._();

  static final _observer = StandLinks._();

  static final ValueNotifier<Uri?> pending = ValueNotifier<Uri?>(null);

  static void listen() {
    WidgetsBinding.instance.addObserver(_observer);
    // Холодный запуск на Android: ссылка приходит начальным маршрутом.
    _take(Uri.tryParse(
      WidgetsBinding.instance.platformDispatcher.defaultRouteName,
    ));
  }

  static bool _take(Uri? uri) {
    if (uri == null || uri.scheme != 'timeserve') return false;
    if (uri.host == 'stand-login') pending.value = uri;
    // Свою ссылку забираем всегда: непринятую iOS открыла бы заново.
    return true;
  }

  @override
  Future<bool> didPushRouteInformation(RouteInformation routeInformation) async =>
      _take(routeInformation.uri);
}
