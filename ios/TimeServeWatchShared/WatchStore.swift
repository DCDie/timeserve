import Foundation

// Контракт с телефоном: docs/APPLE_WATCH.md

struct Command: Codable, Hashable {
  enum Op: String, Codable { case start, reset, save, undo }
  let id: String
  let op: Op
  let at: Int64
  var start: Int64?
  var day: String?
  var minutes: Int?
  var target: String?

  var json: String { String(decoding: (try? JSONEncoder().encode(self)) ?? Data(), as: UTF8.self) }
  init?(json: Any?) {
    guard let s = json as? String,
      let c = try? JSONDecoder().decode(Command.self, from: Data(s.utf8))
    else { return nil }
    self = c
  }
  init(id: String, op: Op, at: Int64, start: Int64?, day: String?, minutes: Int?, target: String?) {
    (self.id, self.op, self.at) = (id, op, at)
    (self.start, self.day, self.minutes, self.target) = (start, day, minutes, target)
  }
}

struct PhoneState: Codable, Equatable {
  var month: String
  var norm = 0
  var goal: Int?
  var studies = 0
  var timer: Int64?
  var acked: [String] = []
  var rejected: [String] = []

  init(month: String, norm: Int = 0, goal: Int? = nil, studies: Int = 0, timer: Int64? = nil,
    acked: [String] = [], rejected: [String] = []
  ) {
    (self.month, self.norm, self.goal, self.studies) = (month, norm, goal, studies)
    (self.timer, self.acked, self.rejected) = (timer, acked, rejected)
  }

  // Без month это не состояние; остальное может отсутствовать.
  init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    month = try c.decode(String.self, forKey: .month)
    norm = (try? c.decode(Int.self, forKey: .norm)) ?? 0
    goal = try? c.decode(Int.self, forKey: .goal)
    studies = (try? c.decode(Int.self, forKey: .studies)) ?? 0
    timer = try? c.decode(Int64.self, forKey: .timer)
    acked = (try? c.decode([String].self, forKey: .acked)) ?? []
    rejected = (try? c.decode([String].self, forKey: .rejected)) ?? []
  }
}

/// То, что рисуют часы: состояние телефона плюс неподтверждённые команды.
struct Snapshot: Equatable {
  var timer: Int64?
  var month: String
  var norm: Int
  var goal: Int?
  var studies: Int
  var synced: Bool

  var progress: Double { goal.map { min(1, Double(norm) / Double($0)) } ?? 0 }
}

struct WatchStore {
  private struct Saved: Codable {
    var state: PhoneState?
    var outbox: [Command] = []
    var saves: [Command] = []  // свои записи: нужны для отмены и отказов
    var lastAt: Int64 = 0
    var rejectedAlert = false
  }

  private let url: URL
  private var data = Saved()

  var outbox: [Command] { data.outbox }
  var rejectedAlert: Bool { data.rejectedAlert }

  init(url: URL) {
    self.url = url
    guard let raw = try? Data(contentsOf: url) else { return }
    if let saved = try? JSONDecoder().decode(Saved.self, from: raw) {
      data = saved
    } else {
      // Не затирать очередь, которую не смогли прочитать.
      try? FileManager.default.moveItem(at: url, to: url.appendingPathExtension("bad"))
    }
  }

  static func shared() -> WatchStore {
    let fm = FileManager.default
    let dir =
      fm.containerURL(forSecurityApplicationGroupIdentifier: "group.com.timeserve.app")
      ?? fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
    try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
    return WatchStore(url: dir.appendingPathComponent("watch.json"))
  }

  private func persist() {
    guard let raw = try? JSONEncoder().encode(data) else { return }
    try? raw.write(to: url, options: .atomic)
  }

  func view(now: Date) -> Snapshot {
    let month = String(Self.day(now).prefix(7))
    let state = data.state
    // Состояние за другой месяц: новый считается с нуля.
    let current = state?.month == month
    var timer = state?.timer
    var norm = current ? state?.norm ?? 0 : 0
    var seen = Set<String>()
    var ended = Set<Int64>()
    var started = Set<Int64>()  // запуски с часов, которых телефон ещё не видел
    for c in data.outbox where seen.insert(c.id).inserted {
      switch c.op {
      case .start:
        if let s = c.start, !ended.contains(s) {
          started.insert(s)
          timer = min(timer ?? s, s)
        }
      case .reset, .save:
        if let s = c.start {
          ended.insert(s)
          // Чужой таймер значит, что s уже закончился. Кроме запуска, ещё не
          // дошедшего до телефона: там он сольётся с идущим.
          if let t = timer, t == s || started.contains(s) && t <= c.at { timer = nil }
        }
        if c.op == .save, c.day?.hasPrefix(month) == true { norm += c.minutes ?? 0 }
      case .undo:
        guard let save = data.saves.first(where: { $0.id == c.target }) else { break }
        if save.day?.hasPrefix(month) == true { norm = max(0, norm - (save.minutes ?? 0)) }
        if timer == nil { timer = save.start }
      }
    }
    return Snapshot(
      timer: timer, month: month, norm: norm, goal: state?.goal.flatMap { $0 > 0 ? $0 : nil },
      studies: current ? state?.studies ?? 0 : 0, synced: state != nil)
  }

  mutating func start(now: Date = Date()) -> Command? {
    guard view(now: now).timer == nil else { return nil }
    return add(.start, now: now)
  }

  mutating func reset(now: Date = Date()) -> Command? {
    guard let timer = view(now: now).timer else { return nil }
    return add(.reset, start: timer, now: now)
  }

  /// start есть только у записи с таймера.
  mutating func save(minutes: Int, day: String, start: Int64? = nil, now: Date = Date()) -> Command? {
    guard (1...1439).contains(minutes) else { return nil }
    return add(.save, start: start, day: day, minutes: minutes, now: now)
  }

  mutating func undo(_ target: String, now: Date = Date()) -> Command? {
    guard data.saves.contains(where: { $0.id == target }),
      !data.outbox.contains(where: { $0.op == .undo && $0.target == target })
    else { return nil }
    return add(.undo, target: target, now: now)
  }

  // Команда ложится на диск раньше, чем уйдёт в WCSession.
  private mutating func add(
    _ op: Command.Op, start: Int64? = nil, day: String? = nil, minutes: Int? = nil,
    target: String? = nil, now: Date
  ) -> Command {
    let at = max(Self.ms(now), data.lastAt + 1)
    let c = Command(
      id: UUID().uuidString, op: op, at: at, start: op == .start ? at : start, day: day,
      minutes: minutes, target: target)
    data.lastAt = at
    data.outbox.append(c)
    if op == .save { data.saves = Array((data.saves + [c]).suffix(50)) }
    persist()
    return c
  }

  mutating func apply(_ state: PhoneState) {
    data.state = state
    let done = Set(state.acked + state.rejected)
    data.outbox.removeAll { done.contains($0.id) }
    let lost = Set(state.rejected)
    if data.saves.contains(where: { lost.contains($0.id) }) {
      data.rejectedAlert = true
      data.saves.removeAll { lost.contains($0.id) }  // чтобы сказать один раз
    }
    persist()
  }

  mutating func clearRejectedAlert() {
    data.rejectedAlert = false
    persist()
  }

  static func ms(_ date: Date) -> Int64 { Int64((date.timeIntervalSince1970 * 1000).rounded()) }
  static func date(_ ms: Int64) -> Date { Date(timeIntervalSince1970: Double(ms) / 1000) }

  static var calendar: Calendar {
    var c = Calendar(identifier: .gregorian)
    c.locale = Locale(identifier: "en_US_POSIX")
    c.timeZone = .current
    return c
  }

  static func day(_ date: Date) -> String {
    let c = calendar.dateComponents([.year, .month, .day], from: date)
    return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
  }

  /// Округление как на телефоне.
  static func prefill(seconds: Double) -> Int {
    seconds < 60 ? 0 : min(1439, Int((seconds / 60).rounded()))
  }

  static func hm(_ minutes: Int) -> String { String(format: "%d:%02d", minutes / 60, minutes % 60) }

  /// Русская дата по шаблону DateFormatter.
  static func ru(_ date: Date, _ format: String) -> String {
    let f = DateFormatter()
    f.locale = Locale(identifier: "ru_RU")
    f.dateFormat = format
    return f.string(from: date)
  }
}
