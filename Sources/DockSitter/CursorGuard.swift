import CoreGraphics
import DockSitterCore
import Foundation
import os

/// Keeps the cursor off the edges that would call the Dock to a wrong display.
/// Runs on its own thread so a busy UI never delays the mouse.
final class CursorGuard: @unchecked Sendable {
    static let syntheticMarker: Int64 = 0x444F_434B

    private static let pressEvents: [CGEventType] = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
    private static let moveEvents: [CGEventType] = [
        .mouseMoved, .leftMouseDragged, .rightMouseDragged, .otherMouseDragged,
    ]

    private struct State {
        var tap: CFMachPort?
        var zones: [GuardZone] = []
        var inputBlockedUntil: ContinuousClock.Instant?
    }

    private let state = OSAllocatedUnfairLock(uncheckedState: State())

    func setZones(_ zones: [GuardZone]) {
        state.withLock { $0.zones = zones }
    }

    /// The block expires by itself, so a stuck app cannot take the mouse away for long.
    func blockUserInput(for duration: Duration) {
        state.withLock { $0.inputBlockedUntil = .now + duration }
    }

    func unblockUserInput() {
        state.withLock { $0.inputBlockedUntil = nil }
    }

    func start() -> Bool {
        if let tap = state.withLockUnchecked(\.tap), CFMachPortIsValid(tap) {
            CGEvent.tapEnable(tap: tap, enable: true)
            return true
        }
        guard let tap = makeTap() else { return false }
        state.withLockUnchecked { $0.tap = tap }
        let thread = Thread { [self] in processEvents() }
        thread.qualityOfService = .userInteractive
        thread.start()
        return true
    }

    func stop() {
        let tap = state.withLockUnchecked { state in
            defer { state.tap = nil }
            return state.tap
        }
        if let tap { CFMachPortInvalidate(tap) }
    }

    private func processEvents() {
        guard let tap = state.withLockUnchecked(\.tap),
            let source = CFMachPortCreateRunLoopSource(nil, tap, 0)
        else { return }
        CFRunLoopAddSource(CFRunLoopGetCurrent(), source, .commonModes)
        CFRunLoopRun()
    }

    private func makeTap() -> CFMachPort? {
        CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: (Self.pressEvents + Self.moveEvents).reduce(0) { $0 | (1 << $1.rawValue) },
            callback: { _, type, event, context in
                let cursorGuard = Unmanaged<CursorGuard>.fromOpaque(context!).takeUnretainedValue()
                return cursorGuard.filter(event, type: type).map(Unmanaged.passUnretained)
            },
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        )
    }

    private func filter(_ event: CGEvent, type: CGEventType) -> CGEvent? {
        let current = state.withLockUnchecked { $0 }
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap = current.tap, Accessibility.isGranted { CGEvent.tapEnable(tap: tap, enable: true) }
            return event
        }
        if event.getIntegerValueField(.eventSourceUserData) == Self.syntheticMarker { return event }
        if let end = current.inputBlockedUntil, .now < end { return nil }

        if Self.moveEvents.contains(type),
            let corrected = current.zones.lazy.compactMap({ $0.clamp(event.location) }).first
        {
            event.location = corrected
        }
        return event
    }
}
