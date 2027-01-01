import SwiftUI
import WatchConnectivity

@main
struct TimeServeWatchApp: App {
  @StateObject private var model = Model.shared

  // Сессия нужна и при фоновом запуске, когда окна нет.
  init() { _ = Model.shared }

  var body: some Scene {
    WindowGroup {
      RootView().environmentObject(model)
    }
    // Чтобы виджет получал состояние без открытия приложения.
    .backgroundTask(.watchConnectivity) {
      while WCSession.default.hasContentPending && !Task.isCancelled {
        try? await Task.sleep(nanoseconds: 200_000_000)
      }
    }
  }
}
