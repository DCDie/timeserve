import SwiftUI
import WidgetKit

private let accent = Color(red: 0x4A / 255, green: 0xA3 / 255, blue: 1)

struct Entry: TimelineEntry {
  let date: Date
  let snapshot: Snapshot
}

struct Provider: TimelineProvider {
  private func entry(_ date: Date) -> Entry {
    Entry(date: date, snapshot: WatchStore.shared().view(now: date))
  }

  func placeholder(in context: Context) -> Entry { entry(Date()) }

  func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
    completion(entry(Date()))
  }

  // Изменения приходят через reloadAllTimelines, здесь только смена дня и месяца.
  func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
    let now = Date()
    let calendar = WatchStore.calendar
    let midnight = calendar.startOfDay(for: calendar.date(byAdding: .day, value: 1, to: now)!)
    completion(Timeline(entries: [entry(now), entry(midnight)], policy: .after(midnight)))
  }
}

struct WidgetView: View {
  @Environment(\.widgetFamily) private var family
  let entry: Entry

  private var s: Snapshot { entry.snapshot }
  private var hours: String { WatchStore.hm(s.norm) }
  private var month: String {
    "Норма месяца: \(hours)" + (s.goal.map { " из \(WatchStore.hm($0))" } ?? "")
  }

  var body: some View {
    content.containerBackground(for: .widget) { Color.clear }
  }

  @ViewBuilder private var content: some View {
    switch family {
    case .accessoryRectangular:
      HStack {
        VStack(alignment: .leading, spacing: 0) {
          Text("TimeServe").font(.headline)
          Group {
            if let timer = s.timer {
              Text(WatchStore.date(timer), style: .timer)
            } else {
              Text(hours)
            }
          }
          .font(.system(.title2, design: .rounded).weight(.bold)).monospacedDigit()
          .foregroundStyle(accent).widgetAccentable()
          Text(s.timer != nil ? "Таймер идёт" : s.goal.map { "из \(WatchStore.hm($0))" } ?? "за месяц")
            .font(.caption2)
        }
        .lineLimit(1).minimumScaleFactor(0.6)
        Spacer(minLength: 0)
        if s.goal != nil { ring("\(Int(s.progress * 100))%") }
      }
      .accessibilityElement(children: .combine)
    case .accessoryCircular:
      Group {
        if s.goal != nil {
          ring("\(s.norm / 60)")
        } else {
          ZStack {
            AccessoryWidgetBackground()
            Text("\(s.norm / 60)").font(.system(.title3, design: .rounded).weight(.bold))
          }
        }
      }
      .accessibilityLabel(month)
    case .accessoryCorner:
      Text(hours)
        .widgetCurvesContent()
        .widgetLabel {
          if s.goal != nil {
            ProgressView(value: s.progress).tint(accent)
          } else {
            Text("TimeServe")
          }
        }
        .accessibilityLabel(month)
    default:
      if let timer = s.timer {
        Text(WatchStore.date(timer), style: .timer)
      } else {
        Text("TimeServe \(hours)")
      }
    }
  }

  private func ring(_ label: String) -> some View {
    Gauge(value: s.progress) {
      Text(label)
    }
    .gaugeStyle(.accessoryCircularCapacity)
    .tint(accent)
  }
}

@main
struct TimeServeWatchWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "TimeServeWatchWidget", provider: Provider()) {
      WidgetView(entry: $0)
    }
    .configurationDisplayName("TimeServe")
    .description("Таймер и норма месяца")
    .supportedFamilies([.accessoryRectangular, .accessoryCircular, .accessoryCorner, .accessoryInline])
  }
}
