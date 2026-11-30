import Foundation

public struct SessionStats: Equatable, Sendable {
    public var totalReps: Int
    public var detectedReps: Int
    public var missedReps: Int
    public var perfectCount: Int
    /// Landed before the perfect window (early + way early).
    public var earlySideCount: Int
    /// Landed after the perfect window (late + way late).
    public var lateSideCount: Int
    /// Mean signed error (ms) over detected reps. Negative = early bias.
    public var meanErrorMs: Double?
    /// Sample standard deviation (ms) over detected reps: lower = more consistent. Needs >= 2 reps.
    public var stdDevMs: Double?

    /// Perfect reps / all reps. Missed reps count against you.
    public var perfectRate: Double { totalReps == 0 ? 0 : Double(perfectCount) / Double(totalReps) }

    public init(results: [RepResult]) {
        totalReps = results.count
        let errors = results.compactMap(\.errorMs)
        detectedReps = errors.count
        missedReps = results.count - errors.count
        perfectCount = results.filter { $0.grade == .perfect }.count
        earlySideCount = results.filter(\.isEarlySide).count
        lateSideCount = results.filter(\.isLateSide).count
        if errors.isEmpty {
            meanErrorMs = nil
        } else {
            meanErrorMs = errors.reduce(0, +) / Double(errors.count)
        }
        if let mean = meanErrorMs, errors.count >= 2 {
            let ss = errors.reduce(0) { $0 + ($1 - mean) * ($1 - mean) }
            stdDevMs = (ss / Double(errors.count - 1)).squareRoot()
        } else {
            stdDevMs = nil
        }
    }

    /// Per-stroke stats, in a stable stroke order, omitting strokes that did not occur.
    public static func byStroke(_ results: [RepResult]) -> [StrokeBreakdown] {
        Stroke.allCases.compactMap { stroke -> StrokeBreakdown? in
            let subset = results.filter { $0.stroke == stroke }
            guard !subset.isEmpty else { return nil }
            return StrokeBreakdown(stroke: stroke, stats: SessionStats(results: subset))
        }
    }
}

public struct StrokeBreakdown: Equatable, Identifiable, Sendable {
    public var stroke: Stroke
    public var stats: SessionStats
    public var id: Stroke { stroke }
}
