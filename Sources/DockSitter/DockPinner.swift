import AppKit
import DockSitterCore
import Observation

@MainActor
@Observable
final class DockPinner {
    enum Status {
        case off, needsPermission, moving, pinned, waitingForFullScreen, edgeCovered, refused
    }

    private enum Key {
        static let isEnabled = "enabled"
        static let allowsElsewhereInFullScreen = "elsewhereInFullScreen"
        static let displayID = "display"
        static let edge = "edge"
    }

    private enum Delay {
        static let settings = Duration.milliseconds(300)
        static let spaceChange = Duration.milliseconds(800)
        static let edgeChange = Duration.milliseconds(1200)
        static let displayChange = Duration.seconds(2)
    }

    private static let checkInterval: TimeInterval = 3
    private static let maximumMovesPerMinute = 3

    private(set) var displays = Display.connected()
    private(set) var status = Status.off

    var isEnabled: Bool { didSet { save(isEnabled, for: Key.isEnabled) } }
    var allowsElsewhereInFullScreen: Bool {
        didSet { save(allowsElsewhereInFullScreen, for: Key.allowsElsewhereInFullScreen) }
    }
    /// Nil follows whichever display is main.
    var displayID: String? { didSet { save(displayID, for: Key.displayID) } }
    var edge: DockEdge { didSet { save(Int(edge.rawValue), for: Key.edge) } }

    @ObservationIgnored private let store = UserDefaults.standard
    @ObservationIgnored private let cursorGuard = CursorGuard()
    @ObservationIgnored private var check: Task<Void, Never>?
    /// Stops the app from taking the cursor over and over when macOS refuses or undoes a move.
    @ObservationIgnored private var hasGivenUp = false
    @ObservationIgnored private var recentMoves: [ContinuousClock.Instant] = []

    init() {
        store.register(defaults: [Key.isEnabled: true])
        isEnabled = store.bool(forKey: Key.isEnabled)
        allowsElsewhereInFullScreen = store.bool(forKey: Key.allowsElsewhereInFullScreen)
        displayID = store.string(forKey: Key.displayID)
        edge =
            DockEdge(rawValue: Int32(truncatingIfNeeded: store.integer(forKey: Key.edge))) ?? SystemDock.edge
            ?? .bottom

        if isEnabled && !Accessibility.isGranted { Accessibility.request() }
        SystemDock.limitResponseTime()
        observeSystem()
        recheck(after: Delay.settings)
    }

    var target: Display? {
        displays.first { $0.id == displayID } ?? displays.first(where: \.isMain)
    }

    func returnDock() {
        recheck(after: Delay.settings)
    }

    private func save(_ value: Any?, for key: String) {
        store.set(value, forKey: key)
        recheck(after: Delay.settings)
    }

    private func observeSystem() {
        SystemEvents.onDisplaysMayHaveChanged { [weak self] in
            self?.displays = Display.connected()
            self?.recheck(after: Delay.displayChange)
        }
        SystemEvents.onSpaceChange { [weak self] in
            self?.updateGuard()
            self?.scheduleCheck(after: Delay.spaceChange)
        }
        // Nothing announces a Dock restart, a side change in System Settings or a permission grant.
        SystemEvents.every(Self.checkInterval) { [weak self] in
            guard let self, check == nil else { return }
            scheduleCheck(after: .zero)
        }
    }

    private func recheck(after delay: Duration) {
        hasGivenUp = false
        recentMoves = []
        updateGuard()
        scheduleCheck(after: delay)
    }

    private func scheduleCheck(after delay: Duration) {
        let previous = check
        previous?.cancel()
        check = Task {
            await previous?.value
            do {
                try await Task.sleep(for: delay)
                try await enforce()
                try Task.checkCancellation()
                check = nil
            } catch {
                // Cancelled: a newer check has taken over.
            }
        }
    }

    private func enforce() async throws {
        updateGuard()
        guard isEnabled else {
            cursorGuard.stop()
            return update(.off)
        }
        guard Accessibility.isGranted, cursorGuard.start() else {
            cursorGuard.stop()
            return update(.needsPermission)
        }
        guard UserSession.isActive else { return }

        if let currentEdge = SystemDock.edge, currentEdge != edge {
            SystemDock.edge = edge
            try await Task.sleep(for: Delay.edgeChange)
        }
        // The Dock has no frame while it restarts. The next periodic check tries again.
        guard let target, SystemDock.frame != nil else { return }
        if isDock(on: target) { return update(.pinned) }
        guard let point = pushPoint(on: target)
        else { return update(.edgeCovered) }
        if FullScreenDetector.isFullScreen(target) { return update(.waitingForFullScreen) }

        let isDragging = NSEvent.pressedMouseButtons != 0
        guard !isDragging else { return }
        recentMoves.removeAll { $0 < .now - .seconds(60) }
        guard !hasGivenUp, recentMoves.count < Self.maximumMovesPerMinute else {
            hasGivenUp = true
            return update(.refused)
        }
        recentMoves.append(.now)
        update(.moving)
        let hasMoved = try await DockMover(cursorGuard: cursorGuard).move(to: point, edge: edge) {
            isDock(on: target)
        }
        try Task.checkCancellation()
        hasGivenUp = !hasMoved
        updateGuard()
        update(hasMoved ? .pinned : .refused)
    }

    private func updateGuard() {
        guard isEnabled, let target,
            pushPoint(on: target) != nil,
            !(allowsElsewhereInFullScreen && FullScreenDetector.isFullScreen(target))
        else { return cursorGuard.setZones([]) }
        // The Dock may be stuck on another display. The user must still be able to reach it there.
        let allowed = [target.frame, dockDisplayFrame].compactMap { $0 }
        cursorGuard.setZones(
            DockGeometry.guardZones(edge: edge, allowed: allowed, displays: displays.map(\.frame)))
    }

    private func pushPoint(on display: Display) -> CGPoint? {
        DockGeometry.pushPoint(on: display.frame, edge: edge, among: displays.map(\.frame))
    }

    private var dockDisplayFrame: CGRect? {
        SystemDock.frame.flatMap { dock in
            DockGeometry.display(holding: dock, edge: edge, among: displays.map(\.frame))
        }
    }

    private func isDock(on display: Display) -> Bool {
        dockDisplayFrame == display.frame
    }

    private func update(_ newStatus: Status) {
        if status != newStatus { status = newStatus }
    }
}
