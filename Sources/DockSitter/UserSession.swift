import CoreGraphics

enum UserSession {
    /// False on the lock screen and while another user is logged in.
    static var isActive: Bool {
        guard let session = CGSessionCopyCurrentDictionary() as? [String: Any] else { return false }
        let isLocked = session["CGSSessionScreenIsLocked"] as? Bool ?? false
        let isOnConsole = session[kCGSessionOnConsoleKey] as? Bool ?? false
        return isOnConsole && !isLocked
    }
}
