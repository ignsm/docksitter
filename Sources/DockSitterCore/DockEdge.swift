import CoreGraphics

/// Raw values match the CoreDock orientation constants.
public enum DockEdge: Int32, Sendable {
    case bottom = 2
    case left = 3
    case right = 4

    public var outward: CGVector {
        switch self {
        case .bottom: CGVector(dx: 0, dy: 1)
        case .left: CGVector(dx: -1, dy: 0)
        case .right: CGVector(dx: 1, dy: 0)
        }
    }

    var outwardSign: CGFloat { outward.dx + outward.dy }

    func point(along: CGFloat, across: CGFloat) -> CGPoint {
        self == .bottom ? CGPoint(x: along, y: across) : CGPoint(x: across, y: along)
    }
}

extension CGPoint {
    func along(_ edge: DockEdge) -> CGFloat { edge == .bottom ? x : y }
    func across(_ edge: DockEdge) -> CGFloat { edge == .bottom ? y : x }
}

extension CGRect {
    func position(of edge: DockEdge) -> CGFloat {
        switch edge {
        case .bottom: maxY
        case .left: minX
        case .right: maxX
        }
    }

    func oppositePosition(of edge: DockEdge) -> CGFloat {
        switch edge {
        case .bottom: minY
        case .left: maxX
        case .right: minX
        }
    }

    func span(along edge: DockEdge) -> ClosedRange<CGFloat> {
        edge == .bottom ? minX...maxX : minY...maxY
    }
}

extension ClosedRange where Bound == CGFloat {
    var length: CGFloat { upperBound - lowerBound }
    var middle: CGFloat { (lowerBound + upperBound) / 2 }

    func subtracting(_ other: Self) -> [Self] {
        guard overlaps(other) else { return [self] }
        var rest: [Self] = []
        if other.lowerBound > lowerBound { rest.append(lowerBound...other.lowerBound) }
        if other.upperBound < upperBound { rest.append(other.upperBound...upperBound) }
        return rest
    }
}
