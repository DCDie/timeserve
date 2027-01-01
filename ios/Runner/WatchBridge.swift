import Flutter
import WatchConnectivity

/// Принимает команды часов и отдаёт их Dart: docs/APPLE_WATCH.md.
final class WatchBridge: NSObject, WCSessionDelegate {
  static let shared = WatchBridge()

  private let queue = DispatchQueue(label: "com.timeserve.app.watch")
  private let stateKey = "watch_state"
  // Только с главного потока.
  private var channel: FlutterMethodChannel?

  private var inbox: URL {
    FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
      .appendingPathComponent("watch_inbox.json")
  }

  func activate() {
    guard WCSession.isSupported() else { return }
    WCSession.default.delegate = self
    WCSession.default.activate()
  }

  func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "timeserve/watch", binaryMessenger: registrar.messenger())
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else { return result(nil) }
      switch call.method {
      case "pending":
        self.queue.async {
          let commands = (try? self.load()) ?? []
          DispatchQueue.main.async { result(commands) }
        }
      case "done":
        let ids = Set(call.arguments as? [String] ?? [])
        self.queue.async {
          // Не удалилось — придёт снова, Dart узнает id и только подтвердит.
          if let commands = try? self.load() {
            try? self.store(commands.filter { !ids.contains(self.id(of: $0) ?? "") })
          }
          DispatchQueue.main.async { result(nil) }
        }
      case "state":
        if let state = call.arguments as? String {
          UserDefaults.standard.set(state, forKey: self.stateKey)
          self.sendState()
        }
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    self.channel = channel
  }

  private func id(of command: String) -> String? {
    let object = try? JSONSerialization.jsonObject(with: Data(command.utf8))
    guard let id = (object as? [String: Any])?["id"] as? String, !id.isEmpty else { return nil }
    return id
  }

  /// Бросает, если файл не прочитать: тогда поверх него не пишем.
  private func load() throws -> [String] {
    let file = inbox
    guard FileManager.default.fileExists(atPath: file.path) else { return [] }
    let data = try Data(contentsOf: file)
    if let commands = (try? JSONSerialization.jsonObject(with: data)) as? [String] {
      return commands
    }
    // Испорченный файл откладываем в сторону, не удаляем.
    let aside = file.deletingLastPathComponent().appendingPathComponent(
      "watch_inbox.corrupt-\(Int(Date().timeIntervalSince1970 * 1000)).json")
    try FileManager.default.moveItem(at: file, to: aside)
    return []
  }

  private func store(_ commands: [String]) throws {
    try FileManager.default.createDirectory(
      at: inbox.deletingLastPathComponent(), withIntermediateDirectories: true)
    try JSONSerialization.data(withJSONObject: commands)
      .write(to: inbox, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
  }

  private func sendState() {
    guard WCSession.isSupported() else { return }
    let session = WCSession.default
    guard session.activationState == .activated, session.isPaired, session.isWatchAppInstalled,
      let state = UserDefaults.standard.string(forKey: stateKey)
    else { return }
    do {
      try session.updateApplicationContext(["state": state])
    } catch {
      NSLog("Watch state not sent: %@", error.localizedDescription)
    }
  }

  func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
    guard let command = userInfo["cmd"] as? String, let id = id(of: command) else { return }
    // sync: после возврата система может усыпить приложение.
    queue.sync {
      do {
        let commands = try load()
        if !commands.contains(where: { self.id(of: $0) == id }) {
          try store(commands + [command])
        }
      } catch {
        // Часы пришлют неподтверждённую команду снова.
        NSLog("Watch command not stored: %@", error.localizedDescription)
      }
    }
    DispatchQueue.main.async { self.channel?.invokeMethod("commands", arguments: nil) }
  }

  func session(
    _ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState,
    error: Error?
  ) {
    sendState()
  }

  func sessionWatchStateDidChange(_ session: WCSession) {
    sendState()
  }

  func sessionDidBecomeInactive(_ session: WCSession) {}

  func sessionDidDeactivate(_ session: WCSession) {
    session.activate()
  }
}
