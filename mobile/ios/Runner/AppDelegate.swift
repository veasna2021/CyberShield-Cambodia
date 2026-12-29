import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let appGroupId = "group.kh.cybershield.app"
  private let shareChannelName = "kh.cybershield.app/share"
  private var shareChannel: FlutterMethodChannel?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let messenger = engineBridge.applicationRegistrar.messenger() as? FlutterBinaryMessenger {
      let channel = FlutterMethodChannel(name: shareChannelName, binaryMessenger: messenger)
      shareChannel = channel
      channel.setMethodCallHandler { [weak self] call, result in
        if call.method == "getInitialShare" {
          result(self?.consumeSharedPayload())
        } else {
          result(FlutterMethodNotImplemented)
        }
      }
    }
  }

  override func application(
    _ app: UIApplication,
    open url: URL,
    options: [UIApplication.OpenURLOptionsKey: Any] = [:]
  ) -> Bool {
    if url.scheme == "cybershield" && url.host == "share" {
      if let payload = consumeSharedPayload() {
        shareChannel?.invokeMethod("onShare", arguments: payload)
      }
      return true
    }
    return super.application(app, open: url, options: options)
  }

  private func consumeSharedPayload() -> [String: String]? {
    guard let defaults = UserDefaults(suiteName: appGroupId) else { return nil }
    defer {
      defaults.removeObject(forKey: "pending_share_kind")
      defaults.removeObject(forKey: "pending_share_text")
      defaults.removeObject(forKey: "pending_share_file")
      defaults.synchronize()
    }
    guard let kind = defaults.string(forKey: "pending_share_kind") else { return nil }
    if kind == "text", let text = defaults.string(forKey: "pending_share_text") {
      return ["kind": "text", "text": text]
    }
    if kind == "image", let filePath = defaults.string(forKey: "pending_share_file") {
      return ["kind": "image", "filePath": filePath]
    }
    return nil
  }
}
