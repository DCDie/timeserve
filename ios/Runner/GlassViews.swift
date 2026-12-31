import Flutter
import UIKit

/// Нативные части «жидкого стекла»: панель вкладок и стеклянная подложка.
enum GlassViews {
  static func register(with registrar: FlutterPluginRegistrar) {
    let messenger = registrar.messenger()
    registrar.register(
      GlassFactory { id, args in GlassTabBarView(id: id, args: args, messenger: messenger) },
      withId: "timeserve/glass_tab_bar")
    registrar.register(
      GlassFactory { _, args in GlassBackgroundView(args: args) },
      withId: "timeserve/glass")
  }
}

private final class GlassFactory: NSObject, FlutterPlatformViewFactory {
  private let make: (Int64, [String: Any]) -> FlutterPlatformView

  init(_ make: @escaping (Int64, [String: Any]) -> FlutterPlatformView) { self.make = make }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    FlutterStandardMessageCodec.sharedInstance()
  }

  func create(withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?)
    -> FlutterPlatformView
  {
    make(viewId, args as? [String: Any] ?? [:])
  }
}

private func color(_ argb: NSNumber) -> UIColor {
  let v = argb.uint32Value
  return UIColor(
    red: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255,
    blue: CGFloat(v & 0xFF) / 255, alpha: CGFloat((v >> 24) & 0xFF) / 255)
}

private func style(_ dark: Any?) -> UIUserInterfaceStyle {
  dark as? Bool == true ? .dark : .light
}

private final class GlassTabBarView: NSObject, FlutterPlatformView, UITabBarDelegate {
  private let box = UIView()
  private let bar = UITabBar()
  private let channel: FlutterMethodChannel

  init(id: Int64, args: [String: Any], messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(
      name: "timeserve/glass_tab_bar/\(id)", binaryMessenger: messenger)
    super.init()
    let tabs = [
      ("Статистика", "chart.bar"), ("Посещения", "person.2"), ("Главное", "clock"),
      ("Участки", "map"), ("Настройки", "gearshape"),
    ]
    bar.items = tabs.enumerated().map { index, tab in
      let item = UITabBarItem(title: tab.0, image: UIImage(systemName: tab.1), tag: index)
      item.selectedImage = UIImage(systemName: tab.1 + ".fill")
      return item
    }
    bar.delegate = self
    select(args["index"] as? Int ?? 0)
    if let tint = args["tint"] as? NSNumber { bar.tintColor = color(tint) }
    box.backgroundColor = .clear
    box.overrideUserInterfaceStyle = style(args["dark"])

    // запас сверху: без него край стеклянной капсулы виден линиями поверх листов Flutter
    bar.translatesAutoresizingMaskIntoConstraints = false
    box.addSubview(bar)
    NSLayoutConstraint.activate([
      bar.leadingAnchor.constraint(equalTo: box.leadingAnchor),
      bar.trailingAnchor.constraint(equalTo: box.trailingAnchor),
      bar.topAnchor.constraint(equalTo: box.topAnchor, constant: 10),
      bar.bottomAnchor.constraint(equalTo: box.bottomAnchor),
    ])

    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else { return result(nil) }
      switch call.method {
      case "select": self.select(call.arguments as? Int ?? 0)
      case "brightness": self.box.overrideUserInterfaceStyle = style(call.arguments)
      case "tint":
        if let tint = call.arguments as? NSNumber { self.bar.tintColor = color(tint) }
      default: return result(FlutterMethodNotImplemented)
      }
      result(nil)
    }
  }

  deinit { channel.setMethodCallHandler(nil) }

  private func select(_ index: Int) {
    guard let items = bar.items, items.indices.contains(index) else { return }
    bar.selectedItem = items[index]
  }

  func view() -> UIView { box }

  func tabBar(_ tabBar: UITabBar, didSelect item: UITabBarItem) {
    channel.invokeMethod("selected", arguments: item.tag)
  }
}

private final class GlassEffectView: UIVisualEffectView {
  /// nil — капсула.
  var radius: CGFloat?

  override func layoutSubviews() {
    super.layoutSubviews()
    if #available(iOS 26.0, *) { return }
    layer.cornerRadius = radius ?? bounds.height / 2
  }
}

private final class GlassBackgroundView: NSObject, FlutterPlatformView {
  private let glass = GlassEffectView(effect: nil)

  init(args: [String: Any]) {
    super.init()
    let radius = (args["radius"] as? NSNumber).map { CGFloat($0.doubleValue) }
    let tint = (args["tint"] as? NSNumber).map(color)
    glass.radius = radius
    glass.overrideUserInterfaceStyle = style(args["dark"])
    glass.isUserInteractionEnabled = false
    if #available(iOS 26.0, *) {
      let effect = UIGlassEffect()
      effect.tintColor = tint
      glass.effect = effect
      glass.cornerConfiguration =
        radius.map { .uniformCorners(radius: .fixed($0)) } ?? .capsule()
    } else {
      glass.effect = UIBlurEffect(style: .systemMaterial)
      glass.contentView.backgroundColor = tint
      glass.clipsToBounds = true
    }
  }

  func view() -> UIView { glass }
}
