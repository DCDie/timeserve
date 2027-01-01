import SwiftUI
import WatchConnectivity
import WatchKit
import WidgetKit

enum Route: Hashable {
  case month, manual
  case record(Int64)
  case saved(Command)
}

// Всё состояние меняется только на главном потоке.
final class Model: NSObject, ObservableObject, WCSessionDelegate {
  static let shared = Model()

  @Published private(set) var store = WatchStore.shared()
  @Published var path: [Route] = []

  override private init() {
    super.init()
    WCSession.default.delegate = self
    WCSession.default.activate()
  }

  func start() {
    guard let c = store.start() else { return }
    WKInterfaceDevice.current().play(.start)
    send(c)
  }

  func reset() {
    if let c = store.reset() { send(c) }
  }

  func save(minutes: Int, day: String, start: Int64?) {
    guard let c = store.save(minutes: minutes, day: day, start: start) else { return }
    WKInterfaceDevice.current().play(.success)
    send(c)
    path = [.saved(c)]
  }

  func undo(_ id: String) {
    if let c = store.undo(id) { send(c) }
    path = []
  }

  func clearRejectedAlert() {
    store.clearRejectedAlert()
    path = []  // «Записано» уже неправда
  }

  private func send(_ command: Command) {
    WidgetCenter.shared.reloadAllTimelines()
    // Не активирована: уйдёт из resend после активации.
    if WCSession.default.activationState == .activated {
      WCSession.default.transferUserInfo(["cmd": command.json])
    }
  }

  private func resend() {
    let queued = Set(
      WCSession.default.outstandingUserInfoTransfers.compactMap { Command(json: $0.userInfo["cmd"])?.id })
    for c in store.outbox where !queued.contains(c.id) {
      WCSession.default.transferUserInfo(["cmd": c.json])
    }
  }

  private func receive(_ context: [String: Any]) {
    guard let json = context["state"] as? String,
      let state = try? JSONDecoder().decode(PhoneState.self, from: Data(json.utf8))
    else { return }
    store.apply(state)
    WidgetCenter.shared.reloadAllTimelines()
  }

  func session(_ session: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: Error?) {
    guard state == .activated else { return }
    let context = session.receivedApplicationContext
    DispatchQueue.main.async {
      self.receive(context)
      self.resend()
    }
  }

  func session(_ session: WCSession, didReceiveApplicationContext context: [String: Any]) {
    DispatchQueue.main.async { self.receive(context) }
  }
}
