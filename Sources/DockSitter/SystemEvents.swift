import AppKit

@MainActor
enum SystemEvents {
    static func onDisplaysMayHaveChanged(_ action: @escaping @MainActor () -> Void) {
        observe(NSApplication.didChangeScreenParametersNotification, in: .default, action)
        observe(NSWorkspace.didWakeNotification, in: NSWorkspace.shared.notificationCenter, action)
        observe(
            Notification.Name("com.apple.screenIsUnlocked"), in: DistributedNotificationCenter.default(), action)
    }

    /// Entering and leaving full screen also counts as a Space change.
    static func onSpaceChange(_ action: @escaping @MainActor () -> Void) {
        observe(NSWorkspace.activeSpaceDidChangeNotification, in: NSWorkspace.shared.notificationCenter, action)
    }

    static func every(_ interval: TimeInterval, _ action: @escaping @MainActor () -> Void) {
        let timer = Timer(timeInterval: interval, repeats: true) { _ in
            MainActor.assumeIsolated { action() }
        }
        RunLoop.main.add(timer, forMode: .common)
    }

    private static func observe(
        _ name: Notification.Name, in center: NotificationCenter, _ action: @escaping @MainActor () -> Void
    ) {
        center.addObserver(forName: name, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { action() }
        }
    }
}
