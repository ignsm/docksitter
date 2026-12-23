import CoreGraphics
import Testing
@testable import DockSitterCore

private let laptop = CGRect(x: 0, y: 0, width: 1728, height: 1117)
private let above = CGRect(x: -383, y: -1440, width: 2560, height: 1440)
private let beside = CGRect(x: 1728, y: 0, width: 1920, height: 1080)

@Test func upperDisplayExposesOnlyOverhangs() {
    let free = DockGeometry.exposedIntervals(of: above, edge: .bottom, among: [laptop, above])
    #expect(free == [-383...0, 1728...2177])
}

@Test func fullyCoveredEdgeHasNoPushPoint() {
    let narrow = CGRect(x: 100, y: -900, width: 1440, height: 900)
    #expect(DockGeometry.pushPoint(on: narrow, edge: .bottom, among: [laptop, narrow]) == nil)
    #expect(DockGeometry.pushPoint(on: beside, edge: .left, among: [laptop, beside]) == nil)
}

@Test func guardStopsCursorOnOverhangButNotOnPassage() {
    let zones = DockGeometry.guardZones(edge: .bottom, allowed: [laptop], displays: [laptop, above])
    #expect(zones.compactMap { $0.clamp(CGPoint(x: -200, y: -0.01)) } == [CGPoint(x: -200, y: -3)])
    #expect(zones.compactMap { $0.clamp(CGPoint(x: 864, y: -1)) }.isEmpty)
    #expect(zones.compactMap { $0.clamp(CGPoint(x: 864, y: 1116)) }.isEmpty)
}

@Test func guardCoversDisplayBeside() {
    let zones = DockGeometry.guardZones(edge: .bottom, allowed: [laptop], displays: [laptop, beside])
    #expect(zones.compactMap { $0.clamp(CGPoint(x: 2000, y: 1079)) } == [CGPoint(x: 2000, y: 1077)])
}

@Test func locatesVisibleAndHiddenDock() {
    let displays = [laptop, above]
    let onLaptop = CGRect(x: 34, y: 1043, width: 1660, height: 64)
    let onAbove = CGRect(x: -301, y: -94, width: 2412, height: 84)
    let hiddenUnderAbove = CGRect(x: -301, y: 4, width: 2412, height: 84)
    #expect(DockGeometry.display(holding: onLaptop, edge: .bottom, among: displays) == laptop)
    #expect(DockGeometry.display(holding: onAbove, edge: .bottom, among: displays) == above)
    #expect(DockGeometry.display(holding: hiddenUnderAbove, edge: .bottom, among: displays) == above)
}

@Test func guardCoversSideEdges() {
    let displays = [laptop, above]
    let left = DockGeometry.guardZones(edge: .left, allowed: [laptop], displays: displays)
    let right = DockGeometry.guardZones(edge: .right, allowed: [laptop], displays: displays)
    #expect(left.compactMap { $0.clamp(CGPoint(x: -383, y: -700)) } == [CGPoint(x: -380, y: -700)])
    #expect(right.compactMap { $0.clamp(CGPoint(x: 2176, y: -700)) } == [CGPoint(x: 2174, y: -700)])
}

@Test func pushPointIsOnLastPixelOfLongestExposedPart() {
    let displays = [laptop, above]
    #expect(DockGeometry.pushPoint(on: above, edge: .bottom, among: displays) == CGPoint(x: 1952.5, y: -1))
    #expect(DockGeometry.pushPoint(on: laptop, edge: .left, among: displays) == CGPoint(x: 0, y: 558.5))
    #expect(DockGeometry.pushPoint(on: laptop, edge: .right, among: displays) == CGPoint(x: 1727, y: 558.5))
}

@Test func guardCoversGapTooNarrowToPush() {
    let almostCovered = CGRect(x: -2, y: -900, width: 1730, height: 900)
    let displays = [laptop, almostCovered]
    let zones = DockGeometry.guardZones(edge: .bottom, allowed: [laptop], displays: displays)
    #expect(DockGeometry.pushPoint(on: almostCovered, edge: .bottom, among: displays) == nil)
    #expect(zones.compactMap { $0.clamp(CGPoint(x: -1, y: -1)) } == [CGPoint(x: -1, y: -3)])
}

@Test func guardLeavesFirstColumnOfPassageFree() {
    let zones = DockGeometry.guardZones(edge: .bottom, allowed: [laptop], displays: [laptop, above])
    #expect(zones.compactMap { $0.clamp(CGPoint(x: 0, y: -1)) }.isEmpty)
}

@Test func partlyCoveredEdgeKeepsPushPoint() {
    let point = DockGeometry.pushPoint(on: laptop, edge: .right, among: [laptop, beside])
    #expect(point == CGPoint(x: 1727, y: 1098.5))
}

@Test func guardSkipsEveryAllowedDisplay() {
    let displays = [laptop, above, beside]
    let zones = DockGeometry.guardZones(edge: .bottom, allowed: [laptop, above], displays: displays)
    #expect(zones.compactMap { $0.clamp(CGPoint(x: -200, y: -1)) }.isEmpty)
    #expect(zones.compactMap { $0.clamp(CGPoint(x: 2500, y: 1079)) } == [CGPoint(x: 2500, y: 1077)])
}

@Test func thirdDisplayCoversItsPartOfTheEdge() {
    let free = DockGeometry.exposedIntervals(of: above, edge: .bottom, among: [laptop, above, beside])
    #expect(free == [-383...0])
}

@Test func locatesDockOnSideEdgesAndBesideDisplays() {
    let displays = [laptop, beside]
    let left = CGRect(x: 10, y: 51, width: 42, height: 1000)
    let right = CGRect(x: 3596, y: 51, width: 42, height: 1000)
    let bottom = CGRect(x: 1900, y: 1006, width: 1500, height: 64)
    #expect(DockGeometry.display(holding: left, edge: .left, among: displays) == laptop)
    #expect(DockGeometry.display(holding: right, edge: .right, among: displays) == beside)
    #expect(DockGeometry.display(holding: bottom, edge: .bottom, among: displays) == beside)
}

@Test(arguments: [(-3.0, false), (-2.9, true), (3.0, true), (3.1, false)])
func guardStripReachesThreePixelsBothWays(depth: Double, isInside: Bool) {
    let zone = GuardZone(display: laptop, edge: .bottom, interval: 0...1728)
    #expect((zone.clamp(CGPoint(x: 800, y: laptop.maxY + depth)) != nil) == isInside)
}

@Test func subtractingRanges() {
    let range: ClosedRange<CGFloat> = 0...10
    #expect(range.subtracting(20...30) == [range])
    #expect(range.subtracting(-5...15) == [])
    #expect(range.subtracting(3...6) == [0...3, 6...10])
    #expect(range.subtracting(10...20) == [0...10])
}
