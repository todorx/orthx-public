import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let screenProtection = ScreenProtection()
  private var readAloud: ReadAloudChannel?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // flutter_local_notifications' README step for iOS: without this delegate
    // a notification that arrives while the app is open is not shown.
    UNUserNotificationCenter.current().delegate = self
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "ScreenProtection") {
      screenProtection.listen(on: registrar.messenger())
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "ReadAloud") {
      readAloud = ReadAloudChannel(messenger: registrar.messenger())
    }
  }
}

/// Keeps the Bible text out of screenshots, screen recordings and the app
/// switcher while lib/services/screen_protection.dart asks for it.
///
/// Three guards, because no single one covers everything:
///
///  * Screenshots. iOS has no API that forbids them. The workaround in common
///    use is to move the window's layer inside the layer a secure text field
///    draws its text in, which the system blanks out of screenshots and
///    recordings; turning the field's secure entry off shows the content
///    again. It relies on the text field's private layer layout, so the
///    container is found by what it is rather than by its position, and a
///    release that changes it is reported instead of failing silently.
///    Recheck on a real iPhone on each major iOS release: the Simulator does
///    not blank secure layers, so it cannot show whether this works.
///  * Screen recording, AirPlay and mirroring. `isCaptured` is a public API,
///    so the app covers itself while the screen is being captured whether or
///    not the workaround above still holds.
///  * The app switcher. Its snapshot is taken after the app resigns active,
///    so the app covers itself then too.
final class ScreenProtection {
  private let secureField = UITextField()
  private var embedded = false
  private var isOn = false
  private var cover: UIView?

  func listen(on messenger: FlutterBinaryMessenger) {
    FlutterMethodChannel(name: "orthx/screen_protection", binaryMessenger: messenger)
      .setMethodCallHandler { [weak self] call, result in
        guard call.method == "setProtected", let protect = call.arguments as? Bool else {
          result(FlutterMethodNotImplemented)
          return
        }
        guard let self else {
          result(nil)
          return
        }
        if self.setProtected(protect) {
          result(nil)
        } else {
          // Reaches reportAppError on the Dart side.
          result(
            FlutterError(
              code: "screenshot_guard_unavailable",
              message: "The secure layer was not found; screenshots are not blocked.",
              details: nil))
        }
      }

    let center = NotificationCenter.default
    _ = center.addObserver(
      forName: UIApplication.willResignActiveNotification, object: nil, queue: .main
    ) { [weak self] _ in self?.updateCover(active: false) }
    _ = center.addObserver(
      forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main
    ) { [weak self] _ in self?.updateCover(active: true) }
    _ = center.addObserver(
      forName: UIScreen.capturedDidChangeNotification, object: nil, queue: .main
    ) { [weak self] _ in
      self?.updateCover(active: UIApplication.shared.applicationState == .active)
    }
  }

  private var window: UIWindow? {
    let windows = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .flatMap { $0.windows }
    return windows.first { $0.isKeyWindow } ?? windows.first
  }

  private var isCaptured: Bool {
    window?.windowScene?.screen.isCaptured ?? UIScreen.main.isCaptured
  }

  /// False when protection was asked for and the screenshot guard could not
  /// be put in place. The recording and app-switcher guards work regardless.
  private func setProtected(_ protect: Bool) -> Bool {
    isOn = protect
    // Secure first: the field builds the layer that gets blanked when it is set.
    secureField.isSecureTextEntry = protect
    if protect { embedInSecureField() }
    updateCover(active: UIApplication.shared.applicationState == .active)
    return !protect || embedded
  }

  /// The layer the secure field draws its text in: the one the system blanks.
  /// Named `_UITextLayoutCanvasView` since iOS 15 and `_UITextFieldCanvasView`
  /// before; where neither name is found, the position it has held is tried.
  private func secureContainer() -> CALayer? {
    secureField.layoutIfNeeded()
    let sublayers = secureField.layer.sublayers ?? []
    let named = sublayers.first { layer in
      guard let owner = layer.delegate else { return false }
      return String(describing: type(of: owner)).contains("CanvasView")
    }
    if let named { return named }
    if #available(iOS 17.0, *) { return sublayers.last }
    return sublayers.first
  }

  private func embedInSecureField() {
    guard !embedded, let window, let host = window.layer.superlayer else { return }
    secureField.isUserInteractionEnabled = false
    window.addSubview(secureField)
    guard let container = secureContainer() else {
      secureField.removeFromSuperview()
      NSLog("ScreenProtection: no secure layer in UITextField; screenshots are not blocked")
      return
    }
    host.addSublayer(secureField.layer)
    container.addSublayer(window.layer)
    embedded = true
    let owner = container.delegate.map { String(describing: type(of: $0)) } ?? "none"
    NSLog("ScreenProtection: window embedded in secure layer (%@)", owner)
  }

  /// Covered while protected and either in the background or being captured.
  private func updateCover(active: Bool) {
    if isOn && (!active || isCaptured) {
      showCover()
    } else {
      hideCover()
    }
  }

  private func showCover() {
    guard cover == nil, let window else { return }
    let view = UIView(frame: window.bounds)
    view.backgroundColor = .systemBackground
    view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    window.addSubview(view)
    cover = view
  }

  private func hideCover() {
    cover?.removeFromSuperview()
    cover = nil
  }
}
