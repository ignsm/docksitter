import AppKit

struct Display: Identifiable, Equatable {
    /// Survives reconnects and restarts, unlike CGDirectDisplayID.
    let id: String
    let name: String
    let frame: CGRect
    let isMain: Bool

    static func connected() -> [Display] {
        NSScreen.screens.compactMap { screen in
            let key = NSDeviceDescriptionKey("NSScreenNumber")
            guard let number = screen.deviceDescription[key] as? CGDirectDisplayID,
                let uuid = CGDisplayCreateUUIDFromDisplayID(number)?.takeRetainedValue()
            else { return nil }
            return Display(
                id: CFUUIDCreateString(nil, uuid) as String,
                name: screen.localizedName,
                frame: CGDisplayBounds(number),
                isMain: CGDisplayIsMain(number) != 0
            )
        }
    }
}
