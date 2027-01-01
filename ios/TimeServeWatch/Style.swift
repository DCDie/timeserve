import SwiftUI
import WatchKit

extension Color {
  static let accent = Color(red: 0x4A / 255, green: 0xA3 / 255, blue: 1)
  static let filled = Color(red: 0x0A / 255, green: 0x6F / 255, blue: 0xE0 / 255)
  static let track = Color(red: 0x16 / 255, green: 0x32 / 255, blue: 0x4F / 255)
  static let card = Color(red: 0x1C / 255, green: 0x1C / 255, blue: 0x1E / 255)
}

// Размеры из макета, которые растут вместе с Dynamic Type.
private struct Rounded: ViewModifier {
  @ScaledMetric private var size: CGFloat
  let weight: Font.Weight

  init(size: CGFloat, weight: Font.Weight) {
    _size = ScaledMetric(wrappedValue: size, relativeTo: .body)
    self.weight = weight
  }

  func body(content: Content) -> some View {
    content.font(.system(size: size, weight: weight, design: .rounded)).monospacedDigit()
  }
}

extension View {
  func rounded(_ size: CGFloat, _ weight: Font.Weight = .semibold) -> some View {
    modifier(Rounded(size: size, weight: weight))
  }
}

/// Доля экрана 46 мм из макета: 40 мм получается 0,8.
let screenScale = WKInterfaceDevice.current().screenBounds.height / 248
/// Мелкий текст уменьшаем слабее: система уже уменьшает его на маленьких часах.
let textFit = max(0.9, screenScale)

// Своя капсула: у системных .glass и .bordered высоту не задать, а на экран нужно всё.
struct Pill: ButtonStyle {
  var filled = false
  var height = 48 * screenScale
  /// nil: на всю ширину.
  var width: CGFloat?

  func makeBody(configuration: Configuration) -> some View {
    PillBody(style: self, configuration: configuration)
  }

  private struct PillBody: View {
    @Environment(\.isEnabled) private var isEnabled
    let style: Pill
    let configuration: Configuration

    var body: some View {
      surface(
        configuration.label
          .lineLimit(1).minimumScaleFactor(0.6).padding(.horizontal, 8)
          .frame(maxWidth: style.width ?? .infinity)
          .frame(width: style.width)
          .frame(minHeight: style.height)
          .contentShape(Capsule())
      )
      .opacity(isEnabled ? configuration.isPressed ? 0.7 : 1 : 0.4)
    }

    @ViewBuilder private func surface(_ label: some View) -> some View {
      if #available(watchOS 26, *) {
        label.glassEffect(
          style.filled ? .regular.tint(.filled).interactive() : .regular.interactive(), in: Capsule())
      } else {
        label.background(style.filled ? Color.filled : Color.white.opacity(0.14), in: Capsule())
      }
    }
  }
}

extension View {
  /// Заголовок корневого экрана в строке с часами, как в макете.
  func cornerTitle(_ title: String) -> some View {
    toolbar {
      ToolbarItem(placement: .topBarLeading) {
        Text(title).rounded(15 * textFit).foregroundStyle(Color.accent)
          .lineLimit(1).fixedSize().accessibilityAddTraits(.isHeader)
      }
    }
  }
}

/// Экран целиком; прокрутка включается, только когда крупный шрифт не помещается.
struct Screen<Content: View>: View {
  var edges: Edge.Set = .bottom
  /// Получает высоту, в которую надо уложиться.
  @ViewBuilder let content: (CGFloat) -> Content

  var body: some View {
    GeometryReader { g in
      let bottom = 12 * screenScale
      ScrollView {
        content(g.size.height - bottom)
          .frame(maxWidth: .infinity, minHeight: g.size.height - bottom)
          .padding(.horizontal, 10 * screenScale)
          .padding(.bottom, bottom)
      }
      .scrollBounceBehavior(.basedOnSize)
      .modifier(SharpTop(on: edges.contains(.top)))
    }
    .ignoresSafeArea(edges: edges)
  }
}

// Экран без верхней полосы: системное размытие края смазывало бы значок.
private struct SharpTop: ViewModifier {
  let on: Bool

  func body(content: Content) -> some View {
    if #available(watchOS 26, *), on {
      content.scrollEdgeEffectHidden(true, for: .top)
    } else {
      content
    }
  }
}

struct Bar: View {
  let value: Double

  var body: some View {
    Capsule().fill(Color.track)
      .overlay(alignment: .leading) {
        GeometryReader { g in Capsule().fill(Color.accent).frame(width: g.size.width * value) }
      }
      .clipShape(Capsule())
  }
}
