import CoreGraphics

/// All rects use global Quartz coordinates: origin at the top left of the main display, y grows down.
public enum DockGeometry {
    private static let adjacencyTolerance: CGFloat = 2
    private static let minimumPushLength: CGFloat = 4

    /// Parts of the edge with no other display behind them. macOS shows the Dock only where one exists.
    static func exposedIntervals(
        of display: CGRect, edge: DockEdge, among displays: [CGRect]
    ) -> [ClosedRange<CGFloat>] {
        displays
            .filter { $0 != display && isBehind($0, edge: edge, of: display) }
            .reduce([display.span(along: edge)]) { free, neighbour in
                free.flatMap { $0.subtracting(neighbour.span(along: edge)) }
            }
    }

    public static func guardZones(edge: DockEdge, allowed: [CGRect], displays: [CGRect]) -> [GuardZone] {
        displays.filter { !allowed.contains($0) }.flatMap { display in
            exposedIntervals(of: display, edge: edge, among: displays)
                .map { GuardZone(display: display, edge: edge, interval: $0) }
        }
    }

    /// Compares edges instead of containment: a hidden Dock lies past its display's edge,
    /// possibly inside the neighbouring display.
    public static func display(holding dock: CGRect, edge: DockEdge, among displays: [CGRect]) -> CGRect? {
        displays
            .filter { $0.span(along: edge).overlaps(dock.span(along: edge)) }
            .min { distance(from: dock, to: edge, of: $0) < distance(from: dock, to: edge, of: $1) }
    }

    public static func pushPoint(on display: CGRect, edge: DockEdge, among displays: [CGRect]) -> CGPoint? {
        exposedIntervals(of: display, edge: edge, among: displays)
            .filter { $0.length >= minimumPushLength }
            .max { $0.length < $1.length }
            .map { interval in
                let lastPixel = display.position(of: edge) - (edge == .left ? 0 : 1)
                return edge.point(along: interval.middle, across: lastPixel)
            }
    }

    private static func isBehind(_ other: CGRect, edge: DockEdge, of display: CGRect) -> Bool {
        abs(other.oppositePosition(of: edge) - display.position(of: edge)) <= adjacencyTolerance
    }

    private static func distance(from dock: CGRect, to edge: DockEdge, of display: CGRect) -> CGFloat {
        let position = display.position(of: edge)
        return min(abs(dock.position(of: edge) - position), abs(dock.oppositePosition(of: edge) - position))
    }
}
