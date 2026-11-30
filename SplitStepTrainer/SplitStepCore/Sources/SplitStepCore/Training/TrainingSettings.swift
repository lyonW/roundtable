import Foundation

public struct TrainingSettings: Codable, Equatable, Sendable {
    public var difficulty: Difficulty = .intermediate
    public var repsPerSession: Int = 20
    /// Rest between reps (s), 1...4. Feedback is shown during the rest.
    public var restSeconds: Double = 2
    public var enabledStrokes: Set<Stroke> = Set(Stroke.allCases)
    public var windows: TimingWindows = .default
    /// Extra output latency the OS does not report (e.g. Bluetooth), in ms. Positive = play earlier.
    public var audioLatencyTrimMs: Double = 0
    /// Speak the landing zone after contact (useful when you cannot see the screen).
    public var announceZones: Bool = true

    public init() {}

    public static let repsRange = 5...100
    public static let restRange = 1.0...4.0

    /// Strokes enabled, in a stable order (Set iteration order is not deterministic).
    public var orderedEnabledStrokes: [Stroke] {
        Stroke.allCases.filter { enabledStrokes.contains($0) }
    }

    public func sanitized() -> TrainingSettings {
        var s = self
        s.repsPerSession = min(max(s.repsPerSession, Self.repsRange.lowerBound), Self.repsRange.upperBound)
        s.restSeconds = min(max(s.restSeconds, Self.restRange.lowerBound), Self.restRange.upperBound)
        if s.enabledStrokes.isEmpty { s.enabledStrokes = Set(Stroke.allCases) }
        if !s.windows.isValid { s.windows = .default }
        return s
    }

    enum CodingKeys: String, CodingKey {
        case difficulty, repsPerSession, restSeconds, enabledStrokes, windows, audioLatencyTrimMs, announceZones
    }

    /// Tolerant decoding: missing keys (from older app versions) fall back to defaults.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = TrainingSettings()
        difficulty = try c.decodeIfPresent(Difficulty.self, forKey: .difficulty) ?? d.difficulty
        repsPerSession = try c.decodeIfPresent(Int.self, forKey: .repsPerSession) ?? d.repsPerSession
        restSeconds = try c.decodeIfPresent(Double.self, forKey: .restSeconds) ?? d.restSeconds
        enabledStrokes = try c.decodeIfPresent(Set<Stroke>.self, forKey: .enabledStrokes) ?? d.enabledStrokes
        windows = try c.decodeIfPresent(TimingWindows.self, forKey: .windows) ?? d.windows
        audioLatencyTrimMs = try c.decodeIfPresent(Double.self, forKey: .audioLatencyTrimMs) ?? d.audioLatencyTrimMs
        announceZones = try c.decodeIfPresent(Bool.self, forKey: .announceZones) ?? d.announceZones
    }
}
