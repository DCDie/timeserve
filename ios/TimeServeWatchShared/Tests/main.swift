// cd ios/TimeServeWatchShared && xcrun swiftc WatchStore.swift Tests/main.swift -o /tmp/watchstore && /tmp/watchstore
import Foundation

let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
try! FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
var n = 0
func fresh() -> WatchStore {
  n += 1
  return WatchStore(url: dir.appendingPathComponent("\(n).json"))
}
func check(_ ok: Bool, _ what: String, line: Int = #line) {
  if !ok {
    print("FAIL line \(line): \(what)")
    exit(1)
  }
}

let cal = WatchStore.calendar
let now = cal.date(from: DateComponents(year: 2027, month: 1, day: 15, hour: 12))!
func later(_ s: Double) -> Date { now.addingTimeInterval(s) }
let today = WatchStore.day(now)
let t0 = WatchStore.ms(now)

// офлайн: старт, запись, отмена
var s = fresh()
check(!s.view(now: now).synced && s.view(now: now).norm == 0, "empty")
let start = s.start(now: now)!
check(s.view(now: now).timer == start.start, "started")
check(s.start(now: later(1)) == nil, "second start")
let save = s.save(minutes: 85, day: today, start: start.start, now: later(5100))!
check(s.view(now: later(5100)).timer == nil && s.view(now: later(5100)).norm == 85, "saved")
let undo = s.undo(save.id, now: later(5101))!
check(s.undo(save.id, now: later(5102)) == nil, "double undo")
check(s.view(now: later(5102)).timer == start.start && s.view(now: later(5102)).norm == 0, "undone")

// перезапуск с диска и монотонный at (даже если часы ушли назад)
s = WatchStore(url: dir.appendingPathComponent("\(n).json"))
check(s.outbox == [start, save, undo], "restart")
let back = s.reset(now: later(-1000))!
check(back.at == undo.at + 1, "monotone at")

// подтверждения убирают команды без двойного счёта
s = fresh()
s.apply(PhoneState(month: "2027-01", norm: 100, goal: 1800, studies: 2))
let m = s.save(minutes: 30, day: today, now: now)!
check(s.view(now: now).norm == 130 && s.view(now: now).studies == 2, "pending")
let acked = PhoneState(month: "2027-01", norm: 130, goal: 1800, acked: [m.id])
s.apply(acked)
s.apply(acked)
check(s.outbox.isEmpty && s.view(now: now).norm == 130, "acked, duplicate state")
// отмена уже подтверждённой записи
let u = s.undo(m.id, now: later(1))!
check(s.view(now: now).norm == 100, "undo acked")
s.apply(PhoneState(month: "2027-01", norm: 100, acked: [m.id, u.id]))
check(s.outbox.isEmpty && s.view(now: now).norm == 100, "undo acked by phone")

// отказ: один раз
s = fresh()
let r = s.save(minutes: 10, day: today, start: t0 - 600_000, now: now)!
let no = PhoneState(month: "2027-01", norm: 10, acked: [r.id], rejected: [r.id])
s.apply(no)
check(s.rejectedAlert && s.view(now: now).norm == 10, "rejected")
s.clearRejectedAlert()
s.apply(no)
check(!s.rejectedAlert, "alert once")
s.apply(PhoneState(month: "2027-01", acked: ["x"], rejected: ["x"]))
check(!s.rejectedAlert, "foreign id")

// смена месяца
s = fresh()
s.apply(PhoneState(month: "2026-12", norm: 500, goal: 1800, studies: 3))
check(s.view(now: now).norm == 0 && s.view(now: now).studies == 0 && s.view(now: now).goal == 1800, "rollover")
_ = s.save(minutes: 20, day: "2026-12-31", now: now)
_ = s.save(minutes: 15, day: today, now: now)
check(s.view(now: now).norm == 15, "past month day")

// остаётся более ранний таймер; поздний не останавливается старой командой
s = fresh()
s.apply(PhoneState(month: "2027-01", timer: t0 - 5000))
check(s.start(now: now) == nil && s.view(now: now).timer == t0 - 5000, "phone timer")
s = fresh()
let mine = s.start(now: now)!
s.apply(PhoneState(month: "2027-01", timer: t0 - 5000))
check(s.view(now: now).timer == t0 - 5000, "earlier wins")
s.apply(PhoneState(month: "2027-01", timer: t0 + 5000))
check(s.view(now: now).timer == mine.start, "earlier wins 2")
s = fresh()
_ = s.save(minutes: 5, day: today, start: t0 - 900_000, now: now)
s.apply(PhoneState(month: "2027-01", timer: t0 + 5000))
check(s.view(now: now).timer == t0 + 5000, "later timer kept")

// save и reset закончившегося таймера не прячут другой
s = fresh()
s.apply(PhoneState(month: "2027-01", timer: t0 - 900_000))
_ = s.reset(now: now)
s.apply(PhoneState(month: "2027-01", timer: t0 - 5000))
check(s.view(now: now).timer == t0 - 5000, "ended reset keeps other")
_ = s.save(minutes: 5, day: today, start: t0 - 900_000, now: later(1))
check(s.view(now: later(1)).timer == t0 - 5000, "ended save keeps other")
// свой запуск, ещё не дошедший до телефона, сливается с идущим там
s = fresh()
let merged = s.start(now: now)!
_ = s.save(minutes: 5, day: today, start: merged.start, now: later(300))
s.apply(PhoneState(month: "2027-01", timer: t0 - 5000))
check(s.view(now: later(300)).timer == nil, "merged timer stopped")

// разбор и округление
let partial = try! JSONDecoder().decode(
  PhoneState.self, from: Data(#"{"v":1,"month":"2027-01","goal":null,"timer":null,"new":1}"#.utf8))
check(partial.goal == nil && partial.norm == 0, "tolerant")
check((try? JSONDecoder().decode(PhoneState.self, from: Data("{}".utf8))) == nil, "junk")
check(Command(json: save.json) == save && save.json.contains("\"at\":\(save.at)"), "json ms int")
check(s.save(minutes: 0, day: today) == nil && s.save(minutes: 1440, day: today) == nil, "range")
check([59, 60, 89, 90, 100_000].map { WatchStore.prefill(seconds: $0) } == [0, 1, 1, 2, 1439], "prefill")

try? FileManager.default.removeItem(at: dir)
print("OK")
