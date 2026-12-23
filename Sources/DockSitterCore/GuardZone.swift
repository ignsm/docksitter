import CoreGraphics

/// A strip along a display edge that would call the Dock there if the cursor entered it.
public struct GuardZone: Equatable, Sendable {
    /// The Dock reacts to the last pixel of an edge. The rest is a safety margin.
    private static let inset: CGFloat = 3

    let display: CGRect
    let edge: DockEdge
    let interval: ClosedRange<CGFloat>

    /// Returns the corrected cursor position, or nil when the point is outside the strip.
    public func clamp(_ point: CGPoint) -> CGPoint? {
        let along = point.along(edge)
        let position = display.position(of: edge)
        let depth = (point.across(edge) - position) * edge.outwardSign
        guard along >= interval.lowerBound, along < interval.upperBound,
            depth > -Self.inset, depth <= Self.inset
        else { return nil }
        return edge.point(along: along, across: position - Self.inset * edge.outwardSign)
    }
}
