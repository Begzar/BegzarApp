import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  /// The first launch's size, the Windows runner's client size
  /// (`windows/runner/main.cpp`): a phone's, which every screen is laid out for.
  private static let defaultContentSize = NSSize(width: 393, height: 852)

  /// The smallest the window may be: below a small phone's width the
  /// layouts start to clip. A wider window keeps its content a phone's width,
  /// centred (`WideContentFrame`).
  private static let minimumContentSize = NSSize(width: 360, height: 640)

  /// Where macOS keeps the window's last size and place between launches.
  private static let frameName = "BegzarMainWindow"

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    contentViewController = flutterViewController

    styleMask.insert(.resizable)
    contentMinSize = Self.minimumContentSize
    setContentSize(Self.defaultContentSize)
    center()
    // Restores the size and place the user last left it at, if there is one.
    setFrameAutosaveName(Self.frameName)

    RegisterGeneratedPlugins(registry: flutterViewController)
    SystemProxyPlugin.register(with: flutterViewController.engine.binaryMessenger)

    super.awakeFromNib()
  }
}
