import XCTest
@testable import SplitStepCore

final class RepPlannerTests: XCTestCase {
    func makePlans(_ settings: TrainingSettings, count: Int = 500, seed: UInt64 = 42) -> [RepPlan] {
        var planner = RepPlanner(settings: settings, rng: SplitMix64(seed: seed))
        return (0..<count).map { planner.plan(index: $0) }
    }

    func testDeterministicForSeed() {
        XCTAssertEqual(makePlans(TrainingSettings(), count: 20), makePlans(TrainingSettings(), count: 20))
        XCTAssertNotEqual(makePlans(TrainingSettings(), count: 20, seed: 1),
                          makePlans(TrainingSettings(), count: 20, seed: 2))
    }

    func testTimingRangesPerDifficulty() {
        for difficulty in Difficulty.allCases {
            var s = TrainingSettings()
            s.difficulty = difficulty
            let profile = difficulty.profile
            for p in makePlans(s) {
                XCTAssertTrue(profile.flightRange.contains(p.flightDuration))
                XCTAssertTrue((0.6...1.2).contains(p.flightDuration), "spec: shot flight 0.6-1.2 s")
                XCTAssertTrue(profile.prepRange.contains(p.prepDuration))
                XCTAssertGreaterThan(p.swingDuration, 0)
                XCTAssertLessThan(p.swingDuration, p.prepDuration)
                XCTAssertGreaterThan(p.returnDuration, 0)
            }
        }
    }

    func testPrepDurationIsActuallyRandomised() {
        let preps = makePlans(TrainingSettings(), count: 200).map(\.prepDuration)
        let spread = preps.max()! - preps.min()!
        XCTAssertGreaterThan(spread, 0.2)
    }

    func testStrokesAreValidForDepthAndRespectMix() {
        var s = TrainingSettings()
        s.enabledStrokes = [.net, .smash]
        for p in makePlans(s) {
            XCTAssertTrue(s.enabledStrokes.contains(p.stroke))
            XCTAssertTrue(Stroke.playable(from: p.opponentZone.depth).contains(p.stroke))
            XCTAssertEqual(p.returnZone.depth, p.stroke.returnDepth)
        }
    }

    func testOnlyNetMeansOpponentAlwaysAtFront() {
        var s = TrainingSettings()
        s.enabledStrokes = [.net]
        XCTAssertTrue(makePlans(s).allSatisfy { $0.opponentZone.depth == .front && $0.stroke == .net })
    }

    func testAllSixReturnZonesReachableWithFullMix() {
        let zones = Set(makePlans(TrainingSettings()).map(\.returnZone))
        XCTAssertEqual(zones, Set(Zone.all))
    }

    func testEmptyStrokeMixFallsBackToAll() {
        var s = TrainingSettings()
        s.enabledStrokes = []
        let strokes = Set(makePlans(s).map(\.stroke))
        XCTAssertEqual(strokes, Set(Stroke.allCases))
    }
}
