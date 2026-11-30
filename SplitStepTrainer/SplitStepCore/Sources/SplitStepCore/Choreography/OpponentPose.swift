import Foundation

/// A 2D stick-figure pose for the opponent as seen by the player (they face the player).
/// Angles are degrees in the screen plane: 0 = straight up, positive = outward (away from body).
/// The racket arm is on screen-left (right-handed opponent facing you).
public struct OpponentPose: Equatable, Sendable {
    public var arm: Double       // racket-side upper arm, shoulder -> hand
    public var racket: Double    // hand -> racket head
    public var offArm: Double    // non-racket arm
    public var crouch: Double    // 0...1
    public var lunge: Double     // 0...1 (racket leg forward/wide)
    public var turn: Double      // 0...1 (side-on: narrows the shoulders)

    public init(arm: Double, racket: Double, offArm: Double, crouch: Double, lunge: Double, turn: Double) {
        self.arm = arm
        self.racket = racket
        self.offArm = offArm
        self.crouch = crouch
        self.lunge = lunge
        self.turn = turn
    }

    public static let ready = OpponentPose(arm: 45, racket: 15, offArm: 140, crouch: 0.35, lunge: 0, turn: 0)

    public static func lerp(_ a: OpponentPose, _ b: OpponentPose, _ t: Double) -> OpponentPose {
        func l(_ x: Double, _ y: Double) -> Double { x + (y - x) * t }
        return OpponentPose(arm: l(a.arm, b.arm), racket: l(a.racket, b.racket), offArm: l(a.offArm, b.offArm),
                            crouch: l(a.crouch, b.crouch), lunge: l(a.lunge, b.lunge), turn: l(a.turn, b.turn))
    }

    /// Moves `self` further from (amplitude > 1) or closer to (< 1) the ready pose.
    func amplified(_ amplitude: Double) -> OpponentPose {
        let r = OpponentPose.ready
        func a(_ x: Double, _ base: Double) -> Double { base + (x - base) * amplitude }
        func clamp01(_ x: Double) -> Double { min(max(x, 0), 1) }
        return OpponentPose(arm: min(a(arm, r.arm), 170), racket: a(racket, r.racket), offArm: a(offArm, r.offArm),
                            crouch: clamp01(a(crouch, r.crouch)), lunge: clamp01(a(lunge, r.lunge)),
                            turn: clamp01(a(turn, r.turn)))
    }
}

public struct StrokeKeyPoses: Equatable, Sendable {
    public var cocked: OpponentPose   // end of backswing
    public var contact: OpponentPose
    public var follow: OpponentPose   // end of follow-through

    public static func of(_ stroke: Stroke, from depth: Depth) -> StrokeKeyPoses {
        let overheadCocked = OpponentPose(arm: 75, racket: 195, offArm: 20, crouch: 0.1, lunge: 0, turn: 0.7)
        let overheadContact = OpponentPose(arm: 12, racket: 5, offArm: 120, crouch: 0.05, lunge: 0, turn: 0.2)
        switch stroke {
        case .clear where depth == .front: // lift
            return StrokeKeyPoses(
                cocked: OpponentPose(arm: 150, racket: 205, offArm: 150, crouch: 0.65, lunge: 1, turn: 0.3),
                contact: OpponentPose(arm: 125, racket: 150, offArm: 150, crouch: 0.6, lunge: 1, turn: 0.2),
                follow: OpponentPose(arm: 25, racket: -15, offArm: 150, crouch: 0.4, lunge: 0.6, turn: 0))
        case .clear:
            return StrokeKeyPoses(
                cocked: overheadCocked, contact: overheadContact,
                follow: OpponentPose(arm: -25, racket: -80, offArm: 160, crouch: 0.3, lunge: 0, turn: 0))
        case .smash:
            return StrokeKeyPoses(
                cocked: overheadCocked,
                contact: OpponentPose(arm: 20, racket: -15, offArm: 130, crouch: 0.1, lunge: 0, turn: 0.1),
                follow: OpponentPose(arm: -40, racket: -155, offArm: 170, crouch: 0.55, lunge: 0, turn: 0))
        case .drop:
            // Same preparation and contact as the clear: the difference is swing speed + follow-through.
            return StrokeKeyPoses(
                cocked: overheadCocked, contact: overheadContact,
                follow: OpponentPose(arm: 5, racket: -35, offArm: 140, crouch: 0.25, lunge: 0, turn: 0.1))
        case .net:
            return StrokeKeyPoses(
                cocked: OpponentPose(arm: 85, racket: 45, offArm: 150, crouch: 0.6, lunge: 1, turn: 0.2),
                contact: OpponentPose(arm: 80, racket: 20, offArm: 150, crouch: 0.6, lunge: 1, turn: 0.2),
                follow: OpponentPose(arm: 78, racket: 10, offArm: 150, crouch: 0.55, lunge: 0.9, turn: 0.1))
        case .drive:
            return StrokeKeyPoses(
                cocked: OpponentPose(arm: 115, racket: 165, offArm: 150, crouch: 0.45, lunge: 0.2, turn: 0.5),
                contact: OpponentPose(arm: 95, racket: 85, offArm: 150, crouch: 0.45, lunge: 0.2, turn: 0.3),
                follow: OpponentPose(arm: 55, racket: -35, offArm: 150, crouch: 0.4, lunge: 0.1, turn: 0.1))
        }
    }
}
