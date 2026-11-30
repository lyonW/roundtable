import Foundation

/// Everything needed to play one rep, with times relative to the player's hit (t = 0).
public struct RepPlan: Codable, Equatable, Sendable {
    public var index: Int
    public var difficulty: Difficulty
    public var stroke: Stroke
    /// Where the player's shot sends the opponent (their half; side in the player's frame).
    public var opponentZone: Zone
    /// Where the opponent's stroke lands on the player's half.
    public var returnZone: Zone
    /// Player's hit -> opponent contact (s).
    public var flightDuration: Double
    /// Opponent backswing start -> contact (s).
    public var prepDuration: Double
    /// Forward swing -> contact (s); the final part of `prepDuration`.
    public var swingDuration: Double
    /// Opponent contact -> shuttle lands (s).
    public var returnDuration: Double
    public var prepAmplitude: Double
    /// Offset of the landing point from the zone centre (m).
    public var landingJitter: Vec2

    public var contactOffset: Double { flightDuration }
    public var prepStartOffset: Double { flightDuration - prepDuration }
    public var landingOffset: Double { flightDuration + returnDuration }

    public init(index: Int, difficulty: Difficulty, stroke: Stroke, opponentZone: Zone, returnZone: Zone,
                flightDuration: Double, prepDuration: Double, swingDuration: Double, returnDuration: Double,
                prepAmplitude: Double, landingJitter: Vec2) {
        self.index = index
        self.difficulty = difficulty
        self.stroke = stroke
        self.opponentZone = opponentZone
        self.returnZone = returnZone
        self.flightDuration = flightDuration
        self.prepDuration = prepDuration
        self.swingDuration = swingDuration
        self.returnDuration = returnDuration
        self.prepAmplitude = prepAmplitude
        self.landingJitter = landingJitter
    }
}

/// Deterministic, seedable RNG (for tests and replayable sessions).
public struct SplitMix64: RandomNumberGenerator, Sendable {
    private var state: UInt64
    public init(seed: UInt64) { state = seed }
    public mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

public struct RepPlanner<G: RandomNumberGenerator> {
    public var settings: TrainingSettings
    private var rng: G

    public init(settings: TrainingSettings, rng: G) {
        self.settings = settings.sanitized()
        self.rng = rng
    }

    public mutating func plan(index: Int) -> RepPlan {
        let enabled = settings.orderedEnabledStrokes
        let profile = settings.difficulty.profile

        // Only send the opponent to depths from which an enabled stroke can be played.
        let depths = Depth.allCases.filter { d in Stroke.playable(from: d).contains { enabled.contains($0) } }
        let depth = depths.randomElement(using: &rng) ?? .mid
        let strokes = Stroke.playable(from: depth).filter { enabled.contains($0) }
        let stroke = strokes.randomElement(using: &rng) ?? .clear

        let opponentSide = Side.allCases.randomElement(using: &rng) ?? .left
        let returnSide = Side.allCases.randomElement(using: &rng) ?? .left

        let flight = Double.random(in: profile.flightRange, using: &rng)
        let prep = Double.random(in: profile.prepRange, using: &rng)
        let swingBase = min(max(prep * 0.28, 0.08), 0.18)
        let swing = min(swingBase * stroke.swingMultiplier, prep * 0.6)
        let returnJitter = Double.random(in: 0.95...1.05, using: &rng)
        let returnDuration = stroke.baseReturnDuration(from: depth) * profile.returnSpeedScale * returnJitter
        let jitter = Vec2(x: Double.random(in: -0.35...0.35, using: &rng),
                          y: Double.random(in: -0.3...0.3, using: &rng))

        return RepPlan(index: index,
                       difficulty: settings.difficulty,
                       stroke: stroke,
                       opponentZone: Zone(depth, opponentSide),
                       returnZone: Zone(stroke.returnDepth, returnSide),
                       flightDuration: flight,
                       prepDuration: prep,
                       swingDuration: swing,
                       returnDuration: returnDuration,
                       prepAmplitude: profile.prepAmplitude,
                       landingJitter: jitter)
    }
}
