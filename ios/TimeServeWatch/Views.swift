import SwiftUI
import WatchKit

private func monthName(_ now: Date) -> String {
  WatchStore.ru(now, "LLLL").capitalized
}

private let syncNote = "Откройте TimeServe на iPhone"

struct RootView: View {
  @EnvironmentObject private var model: Model

  var body: some View {
    NavigationStack(path: $model.path) {
      Group {
        if let timer = model.store.view(now: Date()).timer {
          TimerScreen(start: timer)
        } else {
          StartScreen()
        }
      }
      .navigationDestination(for: Route.self) { route in
        switch route {
        case .month: MonthScreen()
        case .manual: EntryScreen(start: nil)
        case .record(let start): EntryScreen(start: start)
        case .saved(let command): SavedScreen(command: command)
        }
      }
    }
    .tint(.accent)
    .alert(
      "Этот таймер уже записан на iPhone",
      isPresented: Binding(
        get: { model.store.rejectedAlert }, set: { if !$0 { model.clearRejectedAlert() } })
    ) {
      Button("ОК") {}
    }
  }
}

struct StartScreen: View {
  @EnvironmentObject private var model: Model

  var body: some View {
    Screen { height in
      TimelineView(.everyMinute) { context in
        let s = model.store.view(now: context.date)
        let hours = WatchStore.hm(s.norm)
        let sub = s.goal.map { "из \(WatchStore.hm($0))" } ?? monthName(context.date)
        let button = 48 * screenScale
        let ring = max(72, min(124 * screenScale, height - button - (s.synced ? 8 : 36)))
        let line = ring * 0.105
        VStack(spacing: 0) {
          Spacer(minLength: 0)
          NavigationLink(value: Route.month) {
            ZStack {
              Circle().stroke(Color.track, lineWidth: line)
              if s.progress > 0 {
                Circle().trim(from: 0, to: s.progress)
                  .stroke(Color.accent, style: StrokeStyle(lineWidth: line, lineCap: .round))
                  .rotationEffect(.degrees(-90))
              }
              VStack(spacing: 0) {
                Text(hours).rounded(ring * 0.22, .bold)
                Text(sub).rounded(ring * 0.12).foregroundStyle(.secondary)
              }
              .lineLimit(1).minimumScaleFactor(0.5).padding(.horizontal, line + 5)
            }
            .padding(line / 2)
            .frame(width: ring, height: ring)
          }
          .buttonStyle(.plain)
          .accessibilityLabel("Месяц: \(hours) \(sub)")
          Spacer(minLength: 0)

          if !s.synced {
            Text(syncNote).rounded(11 * textFit).foregroundStyle(.secondary)
              .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
              .padding(.bottom, 4)
          }

          HStack(spacing: 8 * screenScale) {
            Button(action: model.start) {
              Label("Начать", systemImage: "play.fill").rounded(17 * textFit)
            }
            .buttonStyle(Pill(filled: true, height: button))
            NavigationLink(value: Route.manual) {
              Image(systemName: "pencil").rounded(20 * textFit)
            }
            .buttonStyle(Pill(height: button, width: button))
            .accessibilityLabel("Записать вручную")
          }
        }
        .frame(minHeight: height)
      }
    }
    .cornerTitle("TimeServe")
  }
}

struct TimerScreen: View {
  @EnvironmentObject private var model: Model
  let start: Int64
  @State private var confirm = false

  var body: some View {
    let date = WatchStore.date(start)
    Screen { height in
      let button = max(36, min(46 * screenScale, height * 0.25))
      VStack(spacing: 5 * screenScale) {
        Spacer(minLength: 0)
        VStack(spacing: 0) {
          TimelineView(.periodic(from: date, by: 1)) { context in
            let s = max(0, Int(context.date.timeIntervalSince(date)))
            Text(String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60))
              .rounded(46 * screenScale, .bold).foregroundStyle(Color.accent)
              .lineLimit(1).minimumScaleFactor(0.5)
          }
          Text(
            "Начат "
              + (WatchStore.calendar.isDateInToday(date) ? "" : WatchStore.ru(date, "d MMMM "))
              + "в " + WatchStore.ru(date, "H:mm")
          )
          .rounded(14 * textFit).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }
        Spacer(minLength: 0)

        NavigationLink(value: Route.record(start)) {
          Text("Записать").rounded(17 * textFit)
        }
        .buttonStyle(Pill(filled: true, height: button))
        Button {
          confirm = true
        } label: {
          Text("Сбросить").rounded(17 * textFit).foregroundStyle(.red)
        }
        .buttonStyle(Pill(height: button))
      }
    }
    .cornerTitle("Служение")
    .alert("Сбросить таймер?", isPresented: $confirm) {
      Button("Сбросить", role: .destructive, action: model.reset)
      Button("Отмена", role: .cancel) {}
    } message: {
      Text("Время пропадёт без записи.")
    }
  }
}

/// Запись с таймера (start) или вручную (nil).
struct EntryScreen: View {
  private enum Field { case hours, minutes }

  @EnvironmentObject private var model: Model
  private let start: Int64?
  @State private var hours: Int
  @State private var minutes: Int
  @State private var back = 0
  @State private var opened = Date()
  @State private var active = Field.minutes
  // Получатель колёсика один на оба поля: фокус между двумя не переезжал за касанием.
  @State private var crown = 0.0
  @FocusState private var crownFocused: Bool

  init(start: Int64?) {
    self.start = start
    let total = start.map {
      WatchStore.prefill(seconds: Date().timeIntervalSince(WatchStore.date($0)))
    } ?? 0
    _hours = State(initialValue: total / 60)
    _minutes = State(initialValue: total % 60)
  }

  private var date: Date {
    if let start { return WatchStore.date(start) }
    return WatchStore.calendar.date(byAdding: .day, value: -back, to: opened) ?? opened
  }

  private var dayName: String {
    if WatchStore.calendar.isDateInToday(date) { return "Сегодня" }
    if WatchStore.calendar.isDateInYesterday(date) { return "Вчера" }
    return WatchStore.ru(date, "EEEE").capitalized
  }

  var body: some View {
    Screen { height in
      let button = max(36, min(44 * screenScale, height * 0.25))
      let step = max(34, 40 * screenScale)
      let gap = 4 * screenScale
      // Остаток после кнопки, подписи единиц, строки с днём и трёх промежутков.
      let above = start == nil ? step : 16 * textFit
      let card = max(44, height - button - above - 16 * textFit - 3 * gap - 1)
      VStack(spacing: gap) {
        if start == nil { stepper(step) }
        HStack(spacing: 6) {
          field("Часы", "ч", $hours, 23, wraps: false, .hours, card)
          field("Минуты", "мин", $minutes, 59, wraps: true, .minutes, card)
        }
        .focusable()
        .focused($crownFocused)
        .digitalCrownRotation(
          detent: $crown, from: -100_000, through: 100_000, by: 1, sensitivity: .low,
          isContinuous: false, isHapticFeedbackEnabled: true
        )
        .focusEffectDisabled()
        .onChange(of: crown) { old, new in turn(Int(new.rounded()) - Int(old.rounded())) }
        if start != nil {
          Text("\(dayName), \(WatchStore.ru(date, "d MMMM"))")
            .rounded(13 * textFit).foregroundStyle(.secondary)
            .lineLimit(1).minimumScaleFactor(0.7)
        }
        Spacer(minLength: 0)
        Button {
          model.save(minutes: hours * 60 + minutes, day: WatchStore.day(date), start: start)
        } label: {
          Text("Сохранить").rounded(17 * textFit)
        }
        .buttonStyle(Pill(filled: true, height: button))
        .disabled(hours == 0 && minutes == 0)
      }
    }
    .defaultFocus($crownFocused, true)
    .onAppear { crownFocused = true }
    // Потерянный фокус возвращаем, иначе колёсико уйдёт странице.
    .onChange(of: crownFocused) { _, focused in
      if !focused { crownFocused = true }
    }
    .navigationTitle(start == nil ? "Вручную" : "Записать")
    .navigationBarTitleDisplayMode(.inline)
  }

  private func stepper(_ height: CGFloat) -> some View {
    HStack(spacing: 0) {
      arrow("chevron.left", "Предыдущий день", height) { back += 1 }
      VStack(spacing: 0) {
        Text(dayName).rounded(15 * textFit)
        Text(WatchStore.ru(date, "d MMMM")).rounded(12 * textFit).foregroundStyle(.secondary)
      }
      .lineLimit(1).minimumScaleFactor(0.6).frame(maxWidth: .infinity)
      .accessibilityElement(children: .combine)
      arrow("chevron.right", "Следующий день", height) { back -= 1 }
        .disabled(back == 0)
    }
    .background(Color.card, in: Capsule())
  }

  private func arrow(
    _ icon: String, _ label: String, _ height: CGFloat, action: @escaping () -> Void
  ) -> some View {
    Button(action: action) {
      Image(systemName: icon).rounded(17).frame(width: 40, height: height)
        .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(label)
  }

  private func turn(_ delta: Int) {
    if active == .hours {
      hours = NumberField.shifted(hours, by: delta, max: 23, wraps: false)
    } else {
      minutes = NumberField.shifted(minutes, by: delta, max: 59, wraps: true)
    }
  }

  private func field(
    _ name: String, _ unit: String, _ value: Binding<Int>, _ max: Int, wraps: Bool,
    _ field: Field, _ height: CGFloat
  ) -> some View {
    NumberField(
      name: name, unit: unit, value: value, max: max, wraps: wraps, active: active == field,
      height: height
    ) {
      active = field
    }
  }
}

// Своё поле вместо Picker: колесо внутри ScrollView не получало ни колёсика, ни свайпа.
private struct NumberField: View {
  let name: String
  let unit: String
  @Binding var value: Int
  let max: Int
  let wraps: Bool
  let active: Bool
  let height: CGFloat
  let activate: () -> Void
  /// Значение в начале перетаскивания.
  @State private var dragFrom: Int?

  /// Значение через delta шагов: по кругу или с упором в край.
  static func shifted(_ from: Int, by delta: Int, max: Int, wraps: Bool) -> Int {
    let v = from + delta
    if wraps { return ((v % (max + 1)) + max + 1) % (max + 1) }
    return min(max, Swift.max(0, v))
  }

  private func shifted(_ from: Int, by delta: Int) -> Int {
    Self.shifted(from, by: delta, max: max, wraps: wraps)
  }

  var body: some View {
    let size = min(30, height * 0.38)
    let shape = RoundedRectangle(cornerRadius: 14)
    VStack(spacing: 1) {
      VStack(spacing: 0) {
        neighbour(-1, size)
        Text("\(value)").rounded(size, .bold)
        neighbour(1, size)
      }
      .frame(maxWidth: .infinity, minHeight: height)
      .background(Color.card, in: shape)
      .overlay(shape.strokeBorder(active ? Color.accent : .clear, lineWidth: 1.5))
      .clipShape(shape)
      Text(unit).rounded(12 * textFit)
        .foregroundStyle(active ? Color.accent : Color.secondary)
    }
    .contentShape(Rectangle())
    .onTapGesture(perform: activate)
    // Раньше прокрутки страницы: вертикальный жест по полю меняет значение.
    .highPriorityGesture(
      DragGesture(minimumDistance: 6)
        .onChanged { drag in
          if dragFrom == nil {
            dragFrom = value
            activate()
          }
          // Тянем вверх: приходит следующее, как у колеса.
          let steps = Int(-drag.translation.height / 12)
          let from = dragFrom ?? value
          let new = shifted(from, by: steps)
          if new != value {
            value = new
            WKInterfaceDevice.current().play(.click)
          }
        }
        .onEnded { _ in dragFrom = nil }
    )
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(name)
    .accessibilityValue("\(value)")
    .accessibilityAdjustableAction { direction in
      let delta = direction == .increment ? 1 : -1
      value = shifted(value, by: delta)
    }
  }

  private func neighbour(_ delta: Int, _ size: CGFloat) -> some View {
    // За краем без переноса соседа нет.
    let hidden = !wraps && !(0...max).contains(value + delta)
    return Text("\(shifted(value, by: delta))").rounded(size * 0.6).foregroundStyle(.secondary)
      .opacity(hidden ? 0 : 0.7)
  }
}

struct SavedScreen: View {
  @EnvironmentObject private var model: Model
  let command: Command

  var body: some View {
    // Часы справа, галочка по центру: можно занять и верхнюю полосу.
    Screen(edges: .vertical) { height in
      TimelineView(.everyMinute) { context in
        let s = model.store.view(now: context.date)
        let button = max(36, min(44 * screenScale, height * 0.2))
        VStack(spacing: 5 * screenScale) {
          Spacer(minLength: 8 * screenScale)
          Image(systemName: "checkmark").font(.system(size: 18 * screenScale, weight: .bold))
            .foregroundStyle(.black)
            .frame(width: 36 * screenScale, height: 36 * screenScale).background(Color.accent, in: Circle())
            .accessibilityHidden(true)
          VStack(spacing: 0) {
            Text("Записано \(WatchStore.hm(command.minutes ?? 0))").rounded(21 * textFit, .bold)
            if command.day?.hasPrefix(s.month) == true {
              Text(
                "В норме \(WatchStore.hm(s.norm))"
                  + (s.goal.map { " из \(WatchStore.hm($0))" } ?? "")
              )
              .rounded(13 * textFit).foregroundStyle(.secondary)
            } else if let past = pastDay {
              Text("За \(past)").rounded(13 * textFit).foregroundStyle(.secondary)
            }
          }
          .lineLimit(1).minimumScaleFactor(0.6)
          if command.day?.hasPrefix(s.month) == true, s.goal != nil {
            Bar(value: s.progress).frame(height: 5).padding(.horizontal, 20)
              .accessibilityLabel("Норма месяца: \(Int(s.progress * 100))%")
          }
          Spacer(minLength: 0)
          Button {
            model.path = []
          } label: {
            Text("Готово").rounded(17 * textFit)
          }
          .buttonStyle(Pill(filled: true, height: button))
          Button {
            model.undo(command.id)
          } label: {
            Text("Отменить").rounded(17 * textFit)
          }
          .buttonStyle(Pill(height: button))
        }
        .frame(minHeight: height)
      }
    }
    .navigationBarBackButtonHidden()
  }

  private var pastDay: String? {
    let parts = (command.day ?? "").split(separator: "-").compactMap { Int($0) }
    guard parts.count == 3,
      let date = WatchStore.calendar.date(
        from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    else { return nil }
    return WatchStore.ru(date, "d MMMM")
  }
}

struct MonthScreen: View {
  @EnvironmentObject private var model: Model

  var body: some View {
    TimelineView(.everyMinute) { context in
      let s = model.store.view(now: context.date)
      Screen { _ in
        VStack(spacing: 5 * screenScale) {
          // Без нормы число встаёт по центру над строками.
          if s.goal == nil { Spacer(minLength: 0) }
          VStack(spacing: -2) {
            Text(WatchStore.hm(s.norm)).rounded(40 * screenScale, .bold)
              .lineLimit(1).minimumScaleFactor(0.5)
            if let goal = s.goal {
              Text("из \(WatchStore.hm(goal))").rounded(14 * textFit).foregroundStyle(.secondary)
            }
          }
          .accessibilityElement(children: .combine)
          if let goal = s.goal {
            Bar(value: s.progress).frame(height: 7 * screenScale).padding(.horizontal, 8)
              .accessibilityLabel("Норма месяца: \(Int(s.progress * 100))%")
            Spacer(minLength: 0)
            row("Осталось", WatchStore.hm(max(0, goal - s.norm)))
          } else {
            Spacer(minLength: 0)
          }
          row("Изучения", "\(s.studies)")
          if !s.synced {
            Text(syncNote).rounded(11 * textFit).foregroundStyle(.secondary)
              .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
          }
        }
      }
      .navigationTitle(monthName(context.date))
      .navigationBarTitleDisplayMode(.inline)
    }
  }

  private func row(_ title: String, _ value: String) -> some View {
    HStack {
      Text(title).rounded(15 * textFit).foregroundStyle(.secondary)
      Spacer()
      Text(value).rounded(18 * textFit, .bold)
    }
    .lineLimit(1).minimumScaleFactor(0.6)
    .padding(.horizontal, 12).padding(.vertical, 6 * screenScale)
    .background(Color.card, in: RoundedRectangle(cornerRadius: 14))
    .accessibilityElement(children: .combine)
  }
}
