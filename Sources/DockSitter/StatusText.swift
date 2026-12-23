import SwiftUI

struct StatusText: View {
    let pinner: DockPinner

    var body: some View {
        switch pinner.status {
        case .off: Text("The Dock is not pinned")
        case .needsPermission: Text("Permission to control this Mac is needed")
        case .moving: Text("Moving the Dock…")
        case .pinned: Text("The Dock is pinned: \(pinner.target?.name ?? "")")
        case .waitingForFullScreen: Text("The Dock will return when you leave full screen")
        case .edgeCovered: Text("Another display covers this side, so macOS cannot show the Dock here")
        case .refused: Text("macOS did not move the Dock here. Try the bottom position")
        }
    }
}
