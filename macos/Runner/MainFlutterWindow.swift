import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)
    registerTtsSettingsChannel(messenger: flutterViewController.engine.binaryMessenger)

    super.awakeFromNib()
  }

  /// The channel that opens System Settings for the Hebrew voice (Carmit).
  private func registerTtsSettingsChannel(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: "io.github.giladmanor.anastasia/tts_settings",
      binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      guard call.method == "openSpokenContentSettings" else {
        result(FlutterMethodNotImplemented)
        return
      }
      // Try the Spoken Content page first. Then the Accessibility page.
      let urls = [
        "x-apple.systempreferences:com.apple.Accessibility-Settings.extension?SpokenContent",
        "x-apple.systempreferences:com.apple.preference.universalaccess?SpokenContent",
        "x-apple.systempreferences:com.apple.preference.universalaccess",
      ]
      for text in urls {
        if let url = URL(string: text), NSWorkspace.shared.open(url) {
          result(true)
          return
        }
      }
      result(false)
    }
  }
}
