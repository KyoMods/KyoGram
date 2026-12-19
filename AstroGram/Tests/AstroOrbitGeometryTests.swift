import XCTest

final class AstroOrbitGeometryTests: XCTestCase {
    func testResumeDoesNotCatchUpElapsedBackgroundTime() {
        var clock = AstroOrbitClock()
        XCTAssertFalse(clock.advance(2))
        XCTAssertTrue(clock.advance(2.05))
        let paused = clock.angle
        clock.pause()
        XCTAssertFalse(clock.advance(9000))
        XCTAssertEqual(clock.angle, paused)
        XCTAssertTrue(clock.advance(9000.05))
        XCTAssertEqual(clock.angle - paused, 2 * .pi / 16 * 0.05, accuracy: 1e-10)
        XCTAssertFalse(clock.advance(.infinity))
    }

    func testRotationActuallyRevealsAndOccludesFacets() {
        let start = AstroOrbitGeometry.frame(angle: 0.30)
        let quarter = AstroOrbitGeometry.frame(angle: 0.30 + .pi/2)
        let end = AstroOrbitGeometry.frame(angle: 0.30 + .pi*2)
        func crystalIDs(_ faces: [AstroOrbitGeometry.Face]) -> Set<Int> {
            Set(faces.filter { $0.material == .crystal }.map(\.id))
        }
        XCTAssertFalse(crystalIDs(start).isEmpty)
        XCTAssertNotEqual(crystalIDs(start), crystalIDs(quarter))
        XCTAssertEqual(crystalIDs(start), crystalIDs(end))
        for (a, b) in zip(start, end) {
            XCTAssertEqual(a.id, b.id)
            XCTAssertEqual(a.depth, b.depth, accuracy: 1e-10)
            for (p, q) in zip(a.points, b.points) {
                XCTAssertEqual(p.x, q.x, accuracy: 1e-10)
                XCTAssertEqual(p.y, q.y, accuracy: 1e-10)
            }
        }
        let moon1 = start.first { $0.material == .moon }!
        let moon2 = quarter.first { $0.material == .moon }!
        func diameter(_ face: AstroOrbitGeometry.Face) -> Double {
            face.points.map(\.x).max()! - face.points.map(\.x).min()!
        }
        // True perspective: the same satellite is bigger when nearer.
        XCTAssertGreaterThan((moon1.depth - moon2.depth) * (diameter(moon1) - diameter(moon2)), 0)
    }

    func testFullOrbitIsFiniteInsideViewportAndDepthOrdered() {
        for step in 0..<120 {
            let frame = AstroOrbitGeometry.frame(angle: 2 * .pi * Double(step) / 120)
            XCTAssertEqual(Set(frame.map(\.id)).count, frame.count)
            XCTAssertEqual(frame.map(\.depth), frame.map(\.depth).sorted())
            let core = frame.filter { $0.material == .crystal }
            let ring = frame.filter { $0.material == .ring }
            XCTAssertGreaterThanOrEqual(core.count, 3)
            XCTAssertGreaterThan(ring.map(\.depth).max()!, core.map(\.depth).max()!)
            XCTAssertLessThan(ring.map(\.depth).min()!, core.map(\.depth).min()!)
            for face in frame {
                for p in face.points {
                    XCTAssertTrue((0...132).contains(p.x) && (0...100).contains(p.y))
                }
            }
            for face in core {
                let p = face.points
                let cross = (p[1].x-p[0].x)*(p[2].y-p[0].y) - (p[1].y-p[0].y)*(p[2].x-p[0].x)
                XCTAssertGreaterThan(cross, 0, "Back faces must be culled")
            }
        }
        XCTAssertEqual(AstroOrbitGeometry.frame(angle: .nan), AstroOrbitGeometry.frame(angle: AstroOrbitGeometry.homeAngle))
    }
}
