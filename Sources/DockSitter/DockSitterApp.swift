import SwiftUI

@main
struct DockSitterApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate

    var body: some Scene {
        MenuBarExtra {
            PinnerMenu(pinner: delegate.pinner, openSettings: delegate.showSettings)
        } label: {
            // Image("…") finds only asset catalog images, and this one is a plain file.
            Image(nsImage: NSImage(named: "MenuBarIconTemplate") ?? NSImage())
                .accessibilityLabel("DockSitter")
        }
    }
}

private struct PinnerMenu: View {
    @Bindable var pinner: DockPinner
    let openSettings: () -> Void

    var body: some View {
        StatusText(pinner: pinner)
        Divider()
        Toggle("Pin the Dock", isOn: $pinner.isEnabled)
        Button("Return the Dock") { pinner.returnDock() }
            .disabled(!pinner.isEnabled)
        Divider()
        DisplayPicker(pinner: pinner).pickerStyle(.inline)
        EdgePicker(pinner: pinner).pickerStyle(.inline)
        Divider()
        Button("Settings…", action: openSettings)
            .keyboardShortcut(",")
        Button("Quit DockSitter") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }
}
