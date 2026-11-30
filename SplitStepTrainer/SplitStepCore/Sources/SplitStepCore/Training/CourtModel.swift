import Foundation

public struct Vec2: Equatable, Codable, Sendable {
    public var x: Double
    public var y: Double
    public init(x: Double, y: Double) { self.x = x; self.y = y }
}

public struct Vec3: Equatable, Codable, Sendable {
    public var x: Double
    public var y: Double
    public var z: Double
    public init(x: Double, y: Double, z: Double) { self.x = x; self.y = y; self.z = z }
}

public enum Depth: String, CaseIterable, Codable, Sendable {
    case front, mid, rear

    public var displayName: String {
        switch self {
        case .front: return "Front"
        case .mid: return "Mid"
        case .rear: return "Rear"
        }
    }

    public var spokenName: String {
        switch self {
        case .front: return "front"
        case .mid: return "middle"
        case .rear: return "back"
        }
    }
}

/// Side as seen from the player's position looking at the net (screen left/right).
public enum Side: String, CaseIterable, Codable, Sendable {
    case left, right

    public var displayName: String { self == .left ? "Left" : "Right" }
    /// -1 for left, +1 for right (court x axis).
    public var sign: Double { self == .left ? -1 : 1 }
}

public struct Zone: Hashable, Codable, Sendable, CustomStringConvertible {
    public var depth: Depth
    public var side: Side

    public init(_ depth: Depth, _ side: Side) {
        self.depth = depth
        self.side = side
    }

    public static let all: [Zone] = Depth.allCases.flatMap { d in Side.allCases.map { Zone(d, $0) } }

    public var displayName: String { "\(depth.displayName) \(side.displayName)" }
    public var spokenName: String { "\(depth.spokenName) \(side.displayName.lowercased())" }
    public var description: String { displayName }
}

/// Court coordinates in metres. Origin at the centre of the player's baseline.
/// x: across the court (negative = player's left). y: towards the opponent. z: height.
public enum Court {
    public static let length = 13.40
    public static let netY = 6.70
    public static let halfWidth = 3.05          // doubles sideline
    public static let singlesHalfWidth = 2.59
    public static let shortServiceFromNet = 1.98
    public static let doublesLongServiceFromBack = 0.76
    public static let netHeight = 1.55

    public static let playerBase = Vec2(x: 0, y: 3.3)
    public static let opponentBase = Vec2(x: 0, y: 10.1)

    /// The player's half is split into 3 equal depth bands x 2 sides.
    public static func zoneBounds(_ zone: Zone) -> (minX: Double, maxX: Double, minY: Double, maxY: Double) {
        let band = netY / 3
        let minY: Double
        switch zone.depth {
        case .rear: minY = 0
        case .mid: minY = band
        case .front: minY = 2 * band
        }
        let minX = zone.side == .left ? -halfWidth : 0
        return (minX, minX + halfWidth, minY, minY + band)
    }

    public static func zoneCenter(_ zone: Zone) -> Vec2 {
        let b = zoneBounds(zone)
        return Vec2(x: (b.minX + b.maxX) / 2, y: (b.minY + b.maxY) / 2)
    }

    /// Where the opponent stands to play a shuttle in `zone` of *their* half.
    /// `zone.side` is expressed in the player's (screen) frame.
    public static func opponentSpot(_ zone: Zone) -> Vec2 {
        let y: Double
        switch zone.depth {
        case .front: y = 8.0
        case .mid: y = 10.05
        case .rear: y = 12.2
        }
        return Vec2(x: 1.25 * zone.side.sign, y: y)
    }

    /// The opponent is right-handed and faces the player, so their racket side is screen-left.
    public static let opponentRacketOffsetX = -0.45
}
