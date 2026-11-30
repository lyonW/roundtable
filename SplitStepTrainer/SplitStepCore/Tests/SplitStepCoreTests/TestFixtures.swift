@testable import SplitStepCore

enum TestFixtures {
    static func plan(stroke: Stroke = .smash, opponent: Zone = Zone(.rear, .left),
                     returnZone: Zone = Zone(.mid, .right)) -> RepPlan {
        RepPlan(index: 0, difficulty: .intermediate, stroke: stroke, opponentZone: opponent, returnZone: returnZone,
                flightDuration: 0.9, prepDuration: 0.6, swingDuration: 0.15, returnDuration: 0.45,
                prepAmplitude: 1.0, landingJitter: Vec2(x: 0, y: 0))
    }

    static func result(_ errorMs: Double?, stroke: Stroke = .smash,
                       windows: TimingWindows = .default) -> RepResult {
        let p = plan(stroke: stroke)
        if let e = errorMs {
            return Scorer.score(index: 0, plan: p, contactTime: 100, landings: [100 + e / 1000], windows: windows)
        }
        return Scorer.score(index: 0, plan: p, contactTime: 100, landings: [], windows: windows)
    }
}
