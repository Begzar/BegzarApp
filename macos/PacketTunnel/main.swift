import Foundation
import NetworkExtension

// A system extension is a process of its own: it hands control to the Network
// Extension framework, which creates PacketTunnelProvider (Info.plist's
// NEProviderClasses) when a tunnel starts.
autoreleasepool {
    NEProvider.startSystemExtensionMode()
}
dispatchMain()
