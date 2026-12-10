import Cocoa
import ObjectiveC
import FlutterMacOS
import NetworkExtension
import SystemExtensions

@main
class AppDelegate: FlutterAppDelegate {
  override func applicationDidFinishLaunching(_ notification: Notification) {
    TunnelExtensionActivator.shared.activate()
    callSuperIfImplemented(#selector(applicationDidFinishLaunching(_:)), notification)
  }

  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return true
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }

  override func applicationWillTerminate(_ notification: Notification) {
    SystemProxyPlugin.shutdownPrivilegedWorker()
    callSuperIfImplemented(#selector(applicationWillTerminate(_:)), notification)
  }

  /// FlutterAppDelegate leaves some NSApplicationDelegate methods to its
  /// subclass, and Firebase's delegate proxy forwards a `super` call to it
  /// regardless: an unimplemented one raises "unrecognized selector", which
  /// AppKit swallows, skipping the rest of the method. Forward only when
  /// Flutter has an implementation.
  private func callSuperIfImplemented(_ selector: Selector, _ notification: Notification) {
    guard FlutterAppDelegate.instancesRespond(to: selector),
          let method = class_getInstanceMethod(FlutterAppDelegate.self, selector)
    else { return }
    typealias Imp = @convention(c) (AnyObject, Selector, Notification) -> Void
    unsafeBitCast(method_getImplementation(method), to: Imp.self)(self, selector, notification)
  }
}

/// Asks macOS to activate the tunnel, a system extension inside the app
/// (Contents/Library/SystemExtensions). A Developer ID build can carry a
/// Network Extension only this way; the App Store's app extension is not
/// allowed outside the store.
///
/// Asked at every launch: an extension already active answers at once, and
/// one from an older build is replaced by this build's. The first time, macOS
/// asks the user to allow it in System Settings, and the tunnel cannot start
/// until they do. macOS activates an extension only from an app in
/// /Applications.
final class TunnelExtensionActivator: NSObject, OSSystemExtensionRequestDelegate {
  static let shared = TunnelExtensionActivator()

  private static let identifier = "cloud.begzar.begzarvpn.Network"

  func activate() {
    NSLog("Begzar tunnel extension: requesting activation")
    let request = OSSystemExtensionRequest.activationRequest(
      forExtensionWithIdentifier: Self.identifier, queue: .main)
    request.delegate = self
    OSSystemExtensionManager.shared.submitRequest(request)
    removeAppExtensionConfigurations()
  }

  func request(
    _ request: OSSystemExtensionRequest,
    actionForReplacingExtension existing: OSSystemExtensionProperties,
    withExtension ext: OSSystemExtensionProperties
  ) -> OSSystemExtensionRequest.ReplacementAction {
    NSLog("Begzar tunnel extension: replacing %@ with %@",
          existing.bundleVersion, ext.bundleVersion)
    return .replace
  }

  func requestNeedsUserApproval(_ request: OSSystemExtensionRequest) {
    NSLog("Begzar tunnel extension: waiting for approval in System Settings")
  }

  func request(
    _ request: OSSystemExtensionRequest,
    didFinishWithResult result: OSSystemExtensionRequest.Result
  ) {
    NSLog("Begzar tunnel extension: activated (result %ld)", result.rawValue)
  }

  private static let configurationsMovedKey = "tunnelConfigurationsMovedToSystemExtension"

  /// A VPN configuration saved while the tunnel was an app extension keeps
  /// being started the old way, through neagent, which no longer finds it, so
  /// every connect times out. Once, the configurations from before are
  /// removed; the next connect saves a new one.
  private func removeAppExtensionConfigurations() {
    let defaults = UserDefaults.standard
    guard !defaults.bool(forKey: Self.configurationsMovedKey) else { return }
    NETunnelProviderManager.loadAllFromPreferences { managers, error in
      guard error == nil else { return }
      let stale = managers ?? []
      guard !stale.isEmpty else {
        defaults.set(true, forKey: Self.configurationsMovedKey)
        return
      }
      let group = DispatchGroup()
      var failed = false
      for manager in stale {
        group.enter()
        manager.removeFromPreferences { error in
          if error != nil { failed = true }
          group.leave()
        }
      }
      group.notify(queue: .main) {
        NSLog("Begzar tunnel extension: removed %ld old configuration(s)%@",
              stale.count, failed ? ", some failed" : "")
        if !failed { defaults.set(true, forKey: Self.configurationsMovedKey) }
      }
    }
  }

  func request(_ request: OSSystemExtensionRequest, didFailWithError error: Error) {
    NSLog("Begzar tunnel extension: activation failed: %@", error.localizedDescription)
  }
}
