import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    self.contentViewController = flutterViewController
    self.setFrame(self.frame, display: true)
    self.minSize = NSSize(width: 960, height: 600)
    // The green button and Control-Command-F give real full screen.
    self.collectionBehavior.insert(.fullScreenPrimary)
    // The game uses the full screen: give the window the size of the visible
    // screen area (without the menu bar and the Dock). The app sets the
    // frame after the start, because the start resets an earlier frame.
    DispatchQueue.main.async { [weak self] in
      guard let self = self else { return }
      let screen = self.screen ?? NSScreen.main
      if let visible = screen?.visibleFrame {
        self.setFrame(visible, display: true, animate: false)
      }
    }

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
