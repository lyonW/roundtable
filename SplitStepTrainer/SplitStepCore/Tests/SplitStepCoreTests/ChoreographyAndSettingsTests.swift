import XCTest
@testable import SplitStepCore

final class ChoreographyTests: XCTestCase {
    func assertClose(_ a: Vec3?, _ b: Vec3, file: StaticString = #filePath, line: UInt = #line) {
        guard let a else { return XCTFail("nil", file: file, line: line) }
        XCTAssertEqual(a.x, b.x, accuracy: 1e-9, file: file, line: line)
        XCTAssertEqual(a.y, b.y, accuracy: 1e-9, file: file, line: line)
        XCTAssertEqual(a.z, b.z, accuracy: 1e-9, file: file, line: line)
    }

    func testShuttlePassesThroughKeyPoints() {
        for stroke in Stroke.allCases {
            let p = TestFixtures.plan(stroke: stroke, opponent: Zone(stroke == .net ? .front : .mid, .right))
            XCTAssertNil(RepChoreography.shuttle(p, -0.01))
            assertClose(RepChoreography.shuttle(p, 0), RepChoreography.hitPoint(p))
            assertClose(RepChoreography.shuttle(p, p.contactOffset), RepChoreography.contactPoint(p))
            assertClose(RepChoreography.shuttle(p, p.landingOffset), RepChoreography.landingPoint(p))
            assertClose(RepChoreography.shuttle(p, p.landingOffset + 5), RepChoreography.landingPoint(p))
        }
    }

    func testArcApex() {
        let a = Vec3(x: 0, y: 0, z: 1), b = Vec3(x: 0, y: 10, z: 3)
        XCTAssertEqual(RepChoreography.arc(from: a, to: b, apex: 6, u: 0.5).z, 6, accuracy: 1e-9)
        // apex == mean of endpoints gives a straight line (used for smashes)
        XCTAssertEqual(RepChoreography.arc(from: a, to: b, apex: 2, u: 0.25).z, 1.5, accuracy: 1e-9)
    }

    func testLandingPointIsInsideZone() {
        for zone in Zone.all {
            let p = TestFixtures.plan(returnZone: zone)
            let l = RepChoreography.landingPoint(p)
            let b = Court.zoneBounds(zone)
            XCTAssertTrue((b.minX...b.maxX).contains(l.x) && (b.minY...b.maxY).contains(l.y), "\(zone)")
        }
    }

    func testPoseHitsContactPoseAtContact() {
        let p = TestFixtures.plan(stroke: .clear)
        let keys = StrokeKeyPoses.of(.clear, from: p.opponentZone.depth)
        XCTAssertEqual(RepChoreography.pose(p, p.contactOffset), keys.contact)
        XCTAssertEqual(RepChoreography.pose(p, p.prepStartOffset - 0.01), .ready)
        XCTAssertEqual(RepChoreography.pose(p, p.contactOffset + 2), .ready)
    }

    func testOpponentReachesSpotBeforeContact() {
        let p = TestFixtures.plan()
        let pos = RepChoreography.opponentPosition(p, p.contactOffset)
        XCTAssertEqual(pos, Court.opponentSpot(p.opponentZone))
    }
}

final class SettingsTests: XCTestCase {
    func testDecodingMissingKeysUsesDefaults() throws {
        let json = #"{"difficulty":"advanced","repsPerSession":30}"#.data(using: .utf8)!
        let s = try JSONDecoder().decode(TrainingSettings.self, from: json)
        XCTAssertEqual(s.difficulty, .advanced)
        XCTAssertEqual(s.repsPerSession, 30)
        XCTAssertEqual(s.restSeconds, 2)
        XCTAssertEqual(s.windows, .default)
        XCTAssertEqual(s.enabledStrokes, Set(Stroke.allCases))
    }

    func testRoundTrip() throws {
        var s = TrainingSettings()
        s.enabledStrokes = [.drop]
        s.windows.perfectLateMs = 80
        let back = try JSONDecoder().decode(TrainingSettings.self, from: JSONEncoder().encode(s))
        XCTAssertEqual(back, s)
    }

    func testSanitize() {
        var s = TrainingSettings()
        s.repsPerSession = 1000
        s.restSeconds = 0.2
        s.enabledStrokes = []
        s.windows.perfectEarlyMs = 500
        let c = s.sanitized()
        XCTAssertEqual(c.repsPerSession, 100)
        XCTAssertEqual(c.restSeconds, 1)
        XCTAssertEqual(c.enabledStrokes, Set(Stroke.allCases))
        XCTAssertEqual(c.windows, .default)
    }
}
