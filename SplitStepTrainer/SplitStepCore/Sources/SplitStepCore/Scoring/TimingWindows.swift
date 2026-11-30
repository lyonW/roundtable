import Foundation

/// Timing windows in milliseconds, relative to opponent contact (error = landing - contact).
///
///     earlyLimit      perfectEarly   0   perfectLate     lateLimit
///   ---- off ----|---- early ----|== perfect ==|---- late ----|---- off ----
public struct TimingWindows: Codable, Equatable, Sendable {
    public var earlyLimitMs: Double = -150
    public var perfectEarlyMs: Double = -50
    public var perfectLateMs: Double = 100
    public var lateLimitMs: Double = 200

    public init() {}

    public init(earlyLimitMs: Double, perfectEarlyMs: Double, perfectLateMs: Double, lateLimitMs: Double) {
        self.earlyLimitMs = earlyLimitMs
        self.perfectEarlyMs = perfectEarlyMs
        self.perfectLateMs = perfectLateMs
        self.lateLimitMs = lateLimitMs
    }

    public static let `default` = TimingWindows()

    public var isValid: Bool {
        earlyLimitMs <= perfectEarlyMs && perfectEarlyMs < perfectLateMs && perfectLateMs <= lateLimitMs
    }

    /// Landings outside this range are not attributed to the rep at all (=> "missed").
    /// It is deliberately wider than the graded range so a badly-timed split still shows up red
    /// instead of vanishing, but narrow enough not to capture unrelated movement.
    public var acceptanceWindowMs: ClosedRange<Double> {
        min(-400, earlyLimitMs - 150)...max(500, lateLimitMs + 200)
    }
}

public enum Grade: String, Codable, Sendable, CaseIterable {
    case perfect, early, late, off, missed
}

public enum MissReason: String, Codable, Sendable {
    /// No landing inside the acceptance window.
    case noLanding
    /// Sensor link was down during the rep (step 3).
    case disconnected
}
