import Darwin

/// Looks up private system functions at run time, so a macOS update that removes one cannot break launch.
enum PrivateSymbol {
    static func load<Function>(_ name: String, as type: Function.Type) -> Function? {
        let allLoadedImages = UnsafeMutableRawPointer(bitPattern: -2)
        return dlsym(allLoadedImages, name).map { unsafeBitCast($0, to: type) }
    }
}
