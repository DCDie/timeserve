import 'package:flutter/foundation.dart';

/// Bridges Android home-screen widget taps with the in-app UI.
///
/// The native widget launches the app with a `homewidget://<action>` URI which
/// `main.dart` translates into [pendingAction]. UI that wants to react (e.g.
/// the home screen) listens to this notifier; when the action is handled it
/// must call [consume] so the same tap is not processed twice.
class WidgetLauncher {
  WidgetLauncher._();

  static final ValueNotifier<String?> pendingAction =
      ValueNotifier<String?>(null);

  static void setAction(String action) {
    pendingAction.value = action;
  }

  static void consume() {
    pendingAction.value = null;
  }
}
