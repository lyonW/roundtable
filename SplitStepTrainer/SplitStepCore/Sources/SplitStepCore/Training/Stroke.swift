import Foundation

public enum Stroke: String, CaseIterable, Codable, Sendable, Identifiable {
    case clear, smash, drop, net, drive

    public var id: String { rawValue }
    public var displayName: String { rawValue.capitalized }

    /// Strokes the opponent can sensibly play from a given depth of their half.
    /// A "clear" from the front is a lift.
    public static func playable(from depth: Depth) -> [Stroke] {
        switch depth {
        case .front: return [.net, .clear]
        case .mid: return [.smash, .drive, .drop, .clear]
        case .rear: return [.clear, .smash, .drop]
        }
    }

    /// Depth of the player's half the stroke lands in.
    public var returnDepth: Depth {
        switch self {
        case .clear: return .rear
        case .smash: return .mid
        case .drop: return .front
        case .net: return .front
        case .drive: return .mid
        }
    }

    /// Height (m) at which the opponent strikes the shuttle.
    public func contactHeight(from depth: Depth) -> Double {
        switch self {
        case .clear: return depth == .front ? 0.8 : 2.6
        case .smash: return 2.7
        case .drop: return 2.6
        case .net: return 1.0
        case .drive: return 1.3
        }
    }

    /// Nominal flight time (s) from the opponent's contact to the floor on the player's side.
    public func baseReturnDuration(from depth: Depth) -> Double {
        switch self {
        case .clear: return depth == .front ? 1.25 : 1.15
        case .smash: return 0.42
        case .drop: return 0.95
        case .net: return 0.85
        case .drive: return 0.55
        }
    }

    /// Peak height (m) of the return trajectory. Equal to the mean of endpoints => straight line.
    public func returnApex(from depth: Depth, contactHeight: Double) -> Double {
        switch self {
        case .clear: return depth == .front ? 6.0 : 7.0
        case .smash: return contactHeight / 2   // straight line down to the floor
        case .drop: return contactHeight + 0.15
        case .net: return 1.9
        case .drive: return 1.85
        }
    }

    /// Multiplier on the forward-swing duration; > 1 reads as a softer stroke.
    public var swingMultiplier: Double {
        switch self {
        case .smash: return 0.8
        case .clear: return 1.0
        case .drop: return 1.4
        case .net: return 1.2
        case .drive: return 0.9
        }
    }
}
