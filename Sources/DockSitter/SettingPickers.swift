import DockSitterCore
import SwiftUI

struct DisplayPicker: View {
    @Bindable var pinner: DockPinner

    var body: some View {
        Picker("Display", selection: $pinner.displayID) {
            Text("Main display").tag(String?.none)
            ForEach(pinner.displays) { Text($0.name).tag(Optional($0.id)) }
            if let id = pinner.displayID, !pinner.displays.contains(where: { $0.id == id }) {
                Text("The chosen display is not connected").tag(Optional(id))
            }
        }
    }
}

struct EdgePicker: View {
    @Bindable var pinner: DockPinner

    var body: some View {
        Picker("Position", selection: $pinner.edge) {
            Text("Left").tag(DockEdge.left)
            Text("Bottom").tag(DockEdge.bottom)
            Text("Right").tag(DockEdge.right)
        }
    }
}
