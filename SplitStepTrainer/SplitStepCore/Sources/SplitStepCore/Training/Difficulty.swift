import Foundation

public enum Difficulty: String, CaseIterable, Codable, Sendable, Identifiable {
    case beginner, intermediate, advanced

    public var id: String { rawValue }
    public var displayName: String { rawValue.capitalized }

    public var profile: DifficultyProfile {
        switch self {
        case .beginner:
            return DifficultyProfile(flightRange: 1.0...1.2, prepRange: 0.75...1.0,
                                     prepAmplitude: 1.35, returnSpeedScale: 1.3)
        case .intermediate:
            return DifficultyProfile(flightRange: 0.8...1.05, prepRange: 0.45...0.75,
                                     prepAmplitude: 1.0, returnSpeedScale: 1.0)
        case .advanced:
            return DifficultyProfile(flightRange: 0.6...0.85, prepRange: 0.3...0.55,
                                     prepAmplitude: 0.8, returnSpeedScale: 0.85)
        }
    }

    public var summary: String {
        switch self {
        case .beginner: return "Slow pace, big exaggerated preparation, no deception."
        case .intermediate: return "Club pace."
        case .advanced: return "Fast pace, compact preparation. (Deception arrives in step 4.)"
        }
    }
}

public struct DifficultyProfile: Equatable, Sendable {
    /// Player's shot: hit -> opponent contact (s). Always inside 0.6...1.2.
    public var flightRange: ClosedRange<Double>
    /// Opponent preparation: start of backswing -> contact (s). Randomised per rep.
    public var prepRange: ClosedRange<Double>
    /// Scales how far the opponent's preparation departs from the ready pose.
    public var prepAmplitude: Double
    /// Multiplier on return flight time (> 1 = slower shuttle).
    public var returnSpeedScale: Double
}
