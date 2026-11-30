import XCTest
@testable import SplitStepCore

final class SessionStatsTests: XCTestCase {
    func testMeanAndSampleStdDev() {
        let s = SessionStats(results: [-40, 20, 80].map { TestFixtures.result($0) })
        XCTAssertEqual(s.meanErrorMs!, 20, accuracy: 1e-6)
        XCTAssertEqual(s.stdDevMs!, 60, accuracy: 1e-6)   // sqrt((3600+0+3600)/2)
        XCTAssertEqual(s.detectedReps, 3)
        XCTAssertEqual(s.missedReps, 0)
    }

    func testMissedRepsExcludedFromErrorButCountAgainstPerfectRate() {
        let s = SessionStats(results: [TestFixtures.result(10), TestFixtures.result(nil),
                                       TestFixtures.result(30), TestFixtures.result(nil)])
        XCTAssertEqual(s.totalReps, 4)
        XCTAssertEqual(s.missedReps, 2)
        XCTAssertEqual(s.meanErrorMs!, 20, accuracy: 1e-6)
        XCTAssertEqual(s.perfectCount, 2)
        XCTAssertEqual(s.perfectRate, 0.5, accuracy: 1e-9)
    }

    func testEarlyLateBiasCountsIncludeWayOff() {
        let s = SessionStats(results: [-300, -100, 0, 150, 350, 120].map { TestFixtures.result($0) })
        XCTAssertEqual(s.earlySideCount, 2)   // -300 (off), -100 (early)
        XCTAssertEqual(s.lateSideCount, 3)    // 150, 120 (late), 350 (off)
        XCTAssertEqual(s.perfectCount, 1)
    }

    func testEmptyAndSingle() {
        let empty = SessionStats(results: [])
        XCTAssertNil(empty.meanErrorMs)
        XCTAssertNil(empty.stdDevMs)
        XCTAssertEqual(empty.perfectRate, 0)

        let one = SessionStats(results: [TestFixtures.result(25)])
        XCTAssertEqual(one.meanErrorMs!, 25, accuracy: 1e-9)
        XCTAssertNil(one.stdDevMs)
    }

    func testByStrokeBreakdown() {
        let results = [TestFixtures.result(0, stroke: .clear), TestFixtures.result(300, stroke: .smash),
                       TestFixtures.result(10, stroke: .clear)]
        let rows = SessionStats.byStroke(results)
        XCTAssertEqual(rows.map { $0.stroke }, [.clear, .smash])
        XCTAssertEqual(rows[0].stats.totalReps, 2)
        XCTAssertEqual(rows[1].stats.perfectCount, 0)
    }
}
