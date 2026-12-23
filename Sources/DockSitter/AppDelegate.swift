import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let pinner = DockPinner()
    private var window: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        if !wasOpenedAtLogin { showSettings() }
    }

    /// A crowded menu bar can hide the icon, so opening the app again must lead to the settings.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        showSettings()
        return false
    }

    func showSettings() {
        if window == nil {
            let window = NSWindow(
                contentViewController: NSHostingController(rootView: SettingsView(pinner: pinner)))
            window.title = "DockSitter"
            window.styleMask = [.titled, .closable]
            window.isReleasedWhenClosed = false
            window.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
            self.window = window
        }
        if let window { moveToCursorScreen(window) }
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
    }

    private func moveToCursorScreen(_ window: NSWindow) {
        let cursor = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { NSMouseInRect(cursor, $0.frame, false) }),
            !window.isVisible || window.screen != screen
        else { return }
        let area = screen.visibleFrame
        window.setFrameOrigin(
            NSPoint(x: area.midX - window.frame.width / 2, y: area.midY - window.frame.height / 2))
    }

    private var wasOpenedAtLogin: Bool {
        let event = NSAppleEventManager.shared().currentAppleEvent
        return event?.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue == keyAELaunchedAsLogInItem
    }
}
