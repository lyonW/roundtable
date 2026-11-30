import Foundation

public struct RepResult: Codable, Equatable, Identifiable, Sendable {
    public var index: Int
    public var stroke: Stroke
    public var difficulty: Difficulty
    public var returnZone: Zone
    /// Uptime (s) of the contact moment as presented to the player.
    public var contactTime: Double
    /// Uptime (s) of the detected landing, if any.
    public var landingTime: Double?
    /// landing - contact, in ms. nil when missed.
    public var errorMs: Double?
    public var grade: Grade
    public var missReason: MissReason?

    public var id: Int { index }

    public init(index: Int, stroke: Stroke, difficulty: Difficulty, returnZone: Zone, contactTime: Double,
                landingTime: Double?, errorMs: Double?, grade: Grade, missReason: MissReason?) {
        self.index = index
        self.stroke = stroke
        self.difficulty = difficulty
        self.returnZone = returnZone
        self.contactTime = contactTime
        self.landingTime = landingTime
        self.errorMs = errorMs
        self.grade = grade
        self.missReason = missReason
    }

    /// Landed before the perfect window (graded early, or off on the early side).
    public var isEarlySide: Bool {
        guard let e = errorMs else { return false }
        return grade == .early || (grade == .off && e < 0)
    }

    /// Landed after the perfect window (graded late, or off on the late side).
    public var isLateSide: Bool {
        guard let e = errorMs else { return false }
        return grade == .late || (grade == .off && e > 0)
    }

    public var gradeLabel: String {
        switch grade {
        case .perfect: return "PERFECT"
        case .early: return "EARLY"
        case .late: return "LATE"
        case .off: return (errorMs ?? 0) < 0 ? "WAY EARLY" : "WAY LATE"
        case .missed: return "MISSED"
        }
    }
}

public enum Scorer {
    public static func grade(errorMs e: Double, windows w: TimingWindows) -> Grade {
        if e >= w.perfectEarlyMs && e <= w.perfectLateMs { return .perfect }
        if e >= w.earlyLimitMs && e < w.perfectEarlyMs { return .early }
        if e > w.perfectLateMs && e <= w.lateLimitMs { return .late }
        return .off
    }

    /// The first landing (chronologically) inside the acceptance window, or nil.
    /// Never interpolates or guesses: no qualifying landing => nil => missed.
    public static func selectLanding(_ landings: [Double], contact: Double, windows: TimingWindows) -> Double? {
        let w = windows.acceptanceWindowMs
        return landings.sorted().first { w.contains(($0 - contact) * 1000) }
    }

    public static func score(index: Int, plan: RepPlan, contactTime: Double, landings: [Double],
                             windows: TimingWindows, forcedMiss: MissReason? = nil) -> RepResult {
        func missed(_ reason: MissReason) -> RepResult {
            RepResult(index: index, stroke: plan.stroke, difficulty: plan.difficulty, returnZone: plan.returnZone,
                      contactTime: contactTime, landingTime: nil, errorMs: nil, grade: .missed, missReason: reason)
        }
        if let forcedMiss { return missed(forcedMiss) }
        guard let landing = selectLanding(landings, contact: contactTime, windows: windows) else {
            return missed(.noLanding)
        }
        let error = (landing - contactTime) * 1000
        return RepResult(index: index, stroke: plan.stroke, difficulty: plan.difficulty, returnZone: plan.returnZone,
                         contactTime: contactTime, landingTime: landing, errorMs: error,
                         grade: grade(errorMs: error, windows: windows), missReason: nil)
    }
}
