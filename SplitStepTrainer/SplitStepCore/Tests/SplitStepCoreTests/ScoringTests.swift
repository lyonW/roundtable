import XCTest
@testable import SplitStepCore

final class ScoringTests: XCTestCase {
    let w = TimingWindows.default

    func testDefaultWindowsMatchSpec() {
        XCTAssertEqual(w.earlyLimitMs, -150)
        XCTAssertEqual(w.perfectEarlyMs, -50)
        XCTAssertEqual(w.perfectLateMs, 100)
        XCTAssertEqual(w.lateLimitMs, 200)
        XCTAssertTrue(w.isValid)
    }

    func testGradeBoundariesAreInclusiveForPerfect() {
        XCTAssertEqual(Scorer.grade(errorMs: 0, windows: w), .perfect)
        XCTAssertEqual(Scorer.grade(errorMs: -50, windows: w), .perfect)
        XCTAssertEqual(Scorer.grade(errorMs: 100, windows: w), .perfect)
        XCTAssertEqual(Scorer.grade(errorMs: -50.001, windows: w), .early)
        XCTAssertEqual(Scorer.grade(errorMs: 100.001, windows: w), .late)
    }

    func testGradeEarlyLateAndOff() {
        XCTAssertEqual(Scorer.grade(errorMs: -150, windows: w), .early)
        XCTAssertEqual(Scorer.grade(errorMs: -150.001, windows: w), .off)
        XCTAssertEqual(Scorer.grade(errorMs: 200, windows: w), .late)
        XCTAssertEqual(Scorer.grade(errorMs: 200.001, windows: w), .off)
        XCTAssertEqual(Scorer.grade(errorMs: -999, windows: w), .off)
        XCTAssertEqual(Scorer.grade(errorMs: 999, windows: w), .off)
    }

    func testCustomWindows() {
        let custom = TimingWindows(earlyLimitMs: -100, perfectEarlyMs: -20, perfectLateMs: 40, lateLimitMs: 80)
        XCTAssertEqual(Scorer.grade(errorMs: -30, windows: custom), .early)
        XCTAssertEqual(Scorer.grade(errorMs: 50, windows: custom), .late)
        XCTAssertEqual(Scorer.grade(errorMs: 90, windows: custom), .off)
        XCTAssertEqual(Scorer.grade(errorMs: 40, windows: custom), .perfect)
    }

    func testInvalidWindows() {
        XCTAssertFalse(TimingWindows(earlyLimitMs: -10, perfectEarlyMs: -50, perfectLateMs: 100, lateLimitMs: 200).isValid)
        XCTAssertFalse(TimingWindows(earlyLimitMs: -150, perfectEarlyMs: 100, perfectLateMs: 100, lateLimitMs: 200).isValid)
        XCTAssertFalse(TimingWindows(earlyLimitMs: -150, perfectEarlyMs: -50, perfectLateMs: 100, lateLimitMs: 90).isValid)
    }

    func testAcceptanceWindowAlwaysContainsGradedRange() {
        XCTAssertEqual(w.acceptanceWindowMs, -400...500)
        let wide = TimingWindows(earlyLimitMs: -400, perfectEarlyMs: -50, perfectLateMs: 100, lateLimitMs: 450)
        XCTAssertEqual(wide.acceptanceWindowMs, -550...650)
    }

    func testSelectLandingPicksFirstInsideWindow() {
        let contact = 1000.0
        let landings = [1000.300, 999.0, 1000.020, 1000.9]   // unsorted on purpose
        // 999.0 is -1000 ms (outside); first inside is 1000.020.
        XCTAssertEqual(Scorer.selectLanding(landings, contact: contact, windows: w)!, 1000.020, accuracy: 1e-9)
    }

    func testSelectLandingNeverGuesses() {
        XCTAssertNil(Scorer.selectLanding([], contact: 10, windows: w))
        XCTAssertNil(Scorer.selectLanding([9.5, 10.6], contact: 10, windows: w))  // -500 and +600 ms
    }

    func testScoreComputesSignedErrorInMs() {
        let plan = TestFixtures.plan()
        let r = Scorer.score(index: 3, plan: plan, contactTime: 500.0, landings: [500.042], windows: w)
        XCTAssertEqual(r.errorMs!, 42, accuracy: 1e-6)
        XCTAssertEqual(r.grade, .perfect)
        XCTAssertEqual(r.index, 3)
        XCTAssertNil(r.missReason)

        let early = Scorer.score(index: 0, plan: plan, contactTime: 500.0, landings: [499.9], windows: w)
        XCTAssertEqual(early.errorMs!, -100, accuracy: 1e-6)
        XCTAssertEqual(early.grade, .early)
        XCTAssertTrue(early.isEarlySide)
        XCTAssertFalse(early.isLateSide)
    }

    func testNoDetectionIsMissed() {
        let r = Scorer.score(index: 0, plan: TestFixtures.plan(), contactTime: 5, landings: [], windows: w)
        XCTAssertEqual(r.grade, .missed)
        XCTAssertNil(r.errorMs)
        XCTAssertNil(r.landingTime)
        XCTAssertEqual(r.missReason, .noLanding)
        XCTAssertEqual(r.gradeLabel, "MISSED")
    }

    func testForcedMissOverridesLandings() {
        let r = Scorer.score(index: 0, plan: TestFixtures.plan(), contactTime: 5, landings: [5.01],
                             windows: w, forcedMiss: .disconnected)
        XCTAssertEqual(r.grade, .missed)
        XCTAssertEqual(r.missReason, .disconnected)
    }

    func testOffLabelsBySign() {
        let plan = TestFixtures.plan()
        XCTAssertEqual(Scorer.score(index: 0, plan: plan, contactTime: 5, landings: [4.7], windows: w).gradeLabel, "WAY EARLY")
        XCTAssertEqual(Scorer.score(index: 0, plan: plan, contactTime: 5, landings: [5.3], windows: w).gradeLabel, "WAY LATE")
    }
}
