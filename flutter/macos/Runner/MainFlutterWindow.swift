import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = frame
    contentViewController = flutterViewController
    setFrame(windowFrame, display: true)
    contentMinSize = NSSize(width: 480, height: 480)
    if let available = screen?.visibleFrame ?? NSScreen.main?.visibleFrame {
      setContentSize(NSSize(width: min(1360, available.width * 0.94),
                            height: min(880, available.height * 0.90)))
      center()
    }
    RegisterGeneratedPlugins(registry: flutterViewController)
    super.awakeFromNib()
  }
}
