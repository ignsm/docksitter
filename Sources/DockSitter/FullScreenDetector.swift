import CoreGraphics
import Foundation

enum FullScreenDetector {
    private typealias MainConnection = @convention(c) () -> Int32
    private typealias CopySpaces = @convention(c) (Int32) -> Unmanaged<CFArray>?
    private static let fullScreenSpaceType = 4

    static func isFullScreen(_ display: Display) -> Bool {
        guard let connection = PrivateSymbol.load("CGSMainConnectionID", as: MainConnection.self),
            let copySpaces = PrivateSymbol.load("CGSCopyManagedDisplaySpaces", as: CopySpaces.self),
            let spaces = copySpaces(connection())?.takeRetainedValue() as? [[String: Any]]
        else { return false }
        let entry = [display.id, "Main"].lazy
            .compactMap { id in spaces.first { $0["Display Identifier"] as? String == id } }
            .first
        let currentSpace = entry?["Current Space"] as? [String: Any]
        return currentSpace?["type"] as? Int == fullScreenSpaceType
    }
}
