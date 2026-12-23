import CoreGraphics
import DockSitterCore

/// macOS has no call to place the Dock on a display, so this repeats what a person does:
/// pushes the cursor against the edge until the Dock arrives, then puts the cursor back.
@MainActor
struct DockMover {
    private static let approachSteps = 20
    private static let approachStepLength: CGFloat = 10
    private static let maximumPushes = 200
    private static let pushesPerCheck = 10
    private static let pushDelta: CGFloat = 20
    private static let timeLimit = Duration.seconds(3)
    private static let eventInterval = Duration.milliseconds(10)

    let cursorGuard: CursorGuard

    func move(to point: CGPoint, edge: DockEdge, hasArrived: () -> Bool) async throws -> Bool {
        guard let original = CGEvent(source: nil)?.location else { return false }
        let deadline = ContinuousClock.now + Self.timeLimit
        cursorGuard.blockUserInput(for: Self.timeLimit)
        defer {
            CGWarpMouseCursorPosition(original)
            CGAssociateMouseAndMouseCursorPosition(1)
            cursorGuard.unblockUserInput()
        }

        let outward = edge.outward
        for step in (1...Self.approachSteps).reversed() {
            let distance = CGFloat(step) * Self.approachStepLength
            try await post(
                CGPoint(x: point.x - outward.dx * distance, y: point.y - outward.dy * distance), outward)
        }
        for push in 1...Self.maximumPushes where .now < deadline {
            // The Dock ignores a cursor that stands still, so it shifts by a pixel along the edge.
            let shift = CGFloat(push % 2)
            try await post(
                CGPoint(x: point.x + abs(outward.dy) * shift, y: point.y + abs(outward.dx) * shift), outward)
            if push.isMultiple(of: Self.pushesPerCheck), hasArrived() { return true }
        }
        return false
    }

    private func post(_ point: CGPoint, _ direction: CGVector) async throws {
        let event = CGEvent(
            mouseEventSource: nil, mouseType: .mouseMoved, mouseCursorPosition: point, mouseButton: .left)
        event?.setIntegerValueField(.mouseEventDeltaX, value: Int64(direction.dx * Self.pushDelta))
        event?.setIntegerValueField(.mouseEventDeltaY, value: Int64(direction.dy * Self.pushDelta))
        event?.setIntegerValueField(.eventSourceUserData, value: CursorGuard.syntheticMarker)
        event?.post(tap: .cghidEventTap)
        try await Task.sleep(for: Self.eventInterval)
    }
}
