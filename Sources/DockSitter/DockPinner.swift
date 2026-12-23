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
        static let recallEnd = Duration.seconds(2)
    }

    private static let checkInterval: TimeInterval = 3
    private static let maximumMovesPerMinute = 3
    private static let dockUseMargin: CGFloat = 40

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
    @ObservationIgnored private var hasMovedAway = false
    /// Set while the user has the Dock back on the full-screen display.
    @ObservationIgnored private var recallEnd: ContinuousClock.Instant?
    @ObservationIgnored private var isTargetFullScreen = false {
        didSet {
            guard isTargetFullScreen != oldValue else { return }
            hasMovedAway = false
            recallEnd = nil
            resetMoveLimit()
        }
    }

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

    private func resetMoveLimit() {
        hasGivenUp = false
        recentMoves = []
    }

    private func recheck(after delay: Duration) {
        resetMoveLimit()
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
        isTargetFullScreen = FullScreenDetector.isFullScreen(target)
        if isTargetFullScreen && allowsElsewhereInFullScreen {
            return try await moveAway(from: target)
        }
        if isDock(on: target) { return update(.pinned) }
        guard pushPoint(on: target) != nil else { return update(.edgeCovered) }
        if isTargetFullScreen { return update(.waitingForFullScreen) }
        try await moveDock(to: target)
        if isDock(on: target) {
            update(.pinned)
        } else if hasGivenUp {
            update(.refused)
        }
    }

    private func moveAway(from target: Display) async throws {
        if isDock(on: target), !isRecalled(), let freeDisplay = freeDisplay(besides: target) {
            try await moveDock(to: freeDisplay)
        }
        if isDock(on: target) { return update(.pinned) }
        hasMovedAway = true
        recallEnd = nil
        update(.waitingForFullScreen)
    }

    /// Only the user brings the Dock back during full screen. It stays until the cursor leaves it.
    private func isRecalled() -> Bool {
        if hasMovedAway {
            hasMovedAway = false
            resetMoveLimit()
            recallEnd = .now + Delay.recallEnd
        }
        guard let end = recallEnd else { return false }
        if isCursorNearDock { recallEnd = .now + Delay.recallEnd }
        return isCursorNearDock || .now < end
    }

    private var isCursorNearDock: Bool {
        guard let dock = SystemDock.frame, let cursor = CGEvent(source: nil)?.location else { return false }
        return dock.insetBy(dx: -Self.dockUseMargin, dy: -Self.dockUseMargin).contains(cursor)
    }

    private func freeDisplay(besides target: Display) -> Display? {
        displays.first {
            $0 != target && pushPoint(on: $0) != nil && !FullScreenDetector.isFullScreen($0)
        }
    }

    private func moveDock(to display: Display) async throws {
        let isDragging = NSEvent.pressedMouseButtons != 0
        guard !isDragging, let point = pushPoint(on: display) else { return }
        recentMoves.removeAll { $0 < .now - .seconds(60) }
        guard !hasGivenUp, recentMoves.count < Self.maximumMovesPerMinute else {
            hasGivenUp = true
            return
        }
        recentMoves.append(.now)
        update(.moving)
        let hasMoved = try await DockMover(cursorGuard: cursorGuard).move(to: point, edge: edge) {
            isDock(on: display)
        }
        try Task.checkCancellation()
        hasGivenUp = !hasMoved
        updateGuard()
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
