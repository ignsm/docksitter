import AppKit
import DockSitterCore

enum SystemDock {
    private typealias GetOrientation =
        @convention(c) (UnsafeMutablePointer<Int32>, UnsafeMutablePointer<Int32>) -> Void
    private typealias SetOrientation = @convention(c) (Int32, Int32) -> Void

    /// `defaults write com.apple.dock orientation` would need a Dock restart. CoreDock applies at once.
    static var edge: DockEdge? {
        get {
            let read = PrivateSymbol.load("CoreDockGetOrientationAndPinning", as: GetOrientation.self)
            var orientation: Int32 = 0
            var pinning: Int32 = 0
            read?(&orientation, &pinning)
            return DockEdge(rawValue: orientation)
        }
        set {
            guard let newValue else { return }
            let write = PrivateSymbol.load("CoreDockSetOrientationAndPinning", as: SetOrientation.self)
            write?(newValue.rawValue, 0)
        }
    }

    /// Without a limit, a Dock that hangs would block this app for several seconds per call.
    static func limitResponseTime() {
        AXUIElementSetMessagingTimeout(AXUIElementCreateSystemWide(), 0.25)
    }

    static var frame: CGRect? {
        guard let dock = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.dock").first
        else { return nil }
        let application = AXUIElementCreateApplication(dock.processIdentifier)
        guard let list = (attribute(kAXChildrenAttribute, of: application) as? [AXUIElement])?.first,
            let position = attribute(kAXPositionAttribute, of: list),
            let size = attribute(kAXSizeAttribute, of: list)
        else { return nil }
        var rect = CGRect.zero
        AXValueGetValue(position as! AXValue, .cgPoint, &rect.origin)
        AXValueGetValue(size as! AXValue, .cgSize, &rect.size)
        return rect
    }

    private static func attribute(_ name: String, of element: AXUIElement) -> AnyObject? {
        var value: AnyObject?
        AXUIElementCopyAttributeValue(element, name as CFString, &value)
        return value
    }
}
