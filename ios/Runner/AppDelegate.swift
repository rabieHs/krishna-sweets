import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  // flutter_stripe's PaymentSheet looks up the root view controller via
  // `UIApplication.shared.delegate?.window??.rootViewController`. In an iOS
  // app that uses UISceneDelegate (Flutter 3.41+ defaults to scenes when
  // `FlutterSceneDelegate` is present), the AppDelegate's `window` is nil —
  // the window lives on the scene. That makes Stripe present its sheet
  // against a detached UIViewController, so the present call silently
  // no-ops and the JS Future never resolves.
  //
  // The fix is to forward `window` to the active scene's window so the
  // legacy lookup path keeps working.
  override var window: UIWindow? {
    get {
      if let activeWindow = (UIApplication.shared.connectedScenes
        .compactMap { $0 as? UIWindowScene }
        .first(where: { $0.activationState == .foregroundActive })
        ?? UIApplication.shared.connectedScenes
          .compactMap { $0 as? UIWindowScene }
          .first)?
        .windows
        .first(where: { $0.isKeyWindow })
        ?? (UIApplication.shared.connectedScenes
          .compactMap { $0 as? UIWindowScene }
          .first)?
          .windows
          .first {
        return activeWindow
      }
      return super.window
    }
    set {
      super.window = newValue
    }
  }

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
  }
}
