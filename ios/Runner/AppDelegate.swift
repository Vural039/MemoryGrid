import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var secureTextField: UITextField?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    let controller : FlutterViewController = window?.rootViewController as! FlutterViewController
    let securityChannel = FlutterMethodChannel(name: "com.memorygrid/security",
                                              binaryMessenger: controller.binaryMessenger)

    securityChannel.setMethodCallHandler({
      [weak self] (call: FlutterMethodCall, result: @escaping FlutterResult) -> Void in
      if call.method == "setSecure" {
        let isSecure = call.arguments as? Bool ?? false
        if let view = controller.view {
          if isSecure {
            self?.makeSecure(view: view)
          } else {
            self?.makeUnsecure()
          }
        }
        result(nil)
      } else {
        result(FlutterMethodNotImplemented)
      }
    })

    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
  }

  private func makeSecure(view: UIView) {
    if secureTextField == nil {
      let field = UITextField()
      field.isSecureTextEntry = true
      view.addSubview(field)
      
      field.translatesAutoresizingMaskIntoConstraints = false
      field.topAnchor.constraint(equalTo: view.topAnchor).isActive = true
      field.bottomAnchor.constraint(equalTo: view.bottomAnchor).isActive = true
      field.leadingAnchor.constraint(equalTo: view.leadingAnchor).isActive = true
      field.trailingAnchor.constraint(equalTo: view.trailingAnchor).isActive = true
      
      if let secureLayout = field.subviews.first {
        secureLayout.isUserInteractionEnabled = false
      }
      secureTextField = field
    }
  }

  private func makeUnsecure() {
    secureTextField?.removeFromSuperview()
    secureTextField = nil
  }
}
