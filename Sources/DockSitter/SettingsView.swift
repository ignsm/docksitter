import ServiceManagement
import SwiftUI

struct SettingsView: View {
    @Bindable var pinner: DockPinner
    @State private var opensAtLogin = SMAppService.mainApp.status == .enabled

    var body: some View {
        Form {
            Section {
                Toggle("Pin the Dock", isOn: $pinner.isEnabled)
                if pinner.status == .needsPermission {
                    LabeledContent {
                        Button("Open Settings…", action: Accessibility.openSystemSettings)
                    } label: {
                        StatusText(pinner: pinner)
                    }
                } else {
                    StatusText(pinner: pinner).foregroundStyle(.secondary)
                }
            }
            Section {
                DisplayPicker(pinner: pinner)
                EdgePicker(pinner: pinner).pickerStyle(.segmented)
            }
            Section {
                Toggle(isOn: $pinner.allowsElsewhereInFullScreen) {
                    Text("Let the Dock open on another display")
                    Text("While the chosen display shows a full-screen app. The Dock returns afterwards.")
                }
                Toggle("Open at login", isOn: $opensAtLogin)
                    .onChange(of: opensAtLogin) { _, enabled in setOpensAtLogin(enabled) }
            }
        }
        .formStyle(.grouped)
        .frame(width: 460)
        .fixedSize()
    }

    private func setOpensAtLogin(_ enabled: Bool) {
        let service = SMAppService.mainApp
        do {
            try enabled ? service.register() : service.unregister()
        } catch {
            NSApp.presentError(error)
        }
        opensAtLogin = service.status == .enabled
    }
}
