import Foundation

/// What to draw at time `t` (seconds since the player's hit) for a rep. Pure function of the plan.
public struct RepFrame: Equatable, Sendable {
    public enum Phase: Equatable, Sendable { case waiting, outgoing, returning, landed }

    public var phase: Phase
    /// Shuttle position (court metres) or nil when not visible.
    public var shuttle: Vec3?
    /// 0...1: how strongly the renderer should pull the shuttle onto the drawn racket head
    /// (the stick figure's racket is stylised, so the 3D contact point and the 2D racket differ).
    public var racketSnap: Double
    public var opponent: Vec2
    public var pose: OpponentPose
}

public enum RepChoreography {
    public static func hitPoint(_ plan: RepPlan) -> Vec3 {
        let z: Double = plan.opponentZone.depth == .front ? 1.0 : 2.2
        return Vec3(x: Court.playerBase.x, y: Court.playerBase.y, z: z)
    }

    public static func contactPoint(_ plan: RepPlan) -> Vec3 {
        let spot = Court.opponentSpot(plan.opponentZone)
        let depth = plan.opponentZone.depth
        return Vec3(x: spot.x + Court.opponentRacketOffsetX, y: spot.y, z: plan.stroke.contactHeight(from: depth))
    }

    public static func landingPoint(_ plan: RepPlan) -> Vec3 {
        let c = Court.zoneCenter(plan.returnZone)
        return Vec3(x: c.x + plan.landingJitter.x, y: c.y + plan.landingJitter.y, z: 0)
    }

    static func outgoingApex(_ plan: RepPlan) -> Double {
        switch plan.opponentZone.depth {
        case .rear: return 6.5
        case .mid: return 4.8
        case .front: return 2.4
        }
    }

    /// Quadratic arc whose height at u = 0.5 equals `apex`; x/y move linearly in u.
    public static func arc(from a: Vec3, to b: Vec3, apex: Double, u: Double) -> Vec3 {
        let zc = 2 * apex - (a.z + b.z) / 2
        let v = 1 - u
        return Vec3(x: a.x + (b.x - a.x) * u,
                    y: a.y + (b.y - a.y) * u,
                    z: v * v * a.z + 2 * u * v * zc + u * u * b.z)
    }

    /// Shuttles decelerate hard: fast off the racket, slow near the end.
    static func decelerate(_ s: Double, _ k: Double) -> Double { 1 - pow(1 - min(max(s, 0), 1), k) }
    static func smoothstep(_ x: Double) -> Double { let t = min(max(x, 0), 1); return t * t * (3 - 2 * t) }
    static func easeIn(_ x: Double) -> Double { let t = min(max(x, 0), 1); return t * t }
    static func easeOut(_ x: Double) -> Double { let t = min(max(x, 0), 1); return 1 - (1 - t) * (1 - t) }
    static func lerp(_ a: Vec2, _ b: Vec2, _ t: Double) -> Vec2 {
        Vec2(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
    }

    public static func frame(plan: RepPlan, t: Double) -> RepFrame {
        RepFrame(phase: phase(plan, t), shuttle: shuttle(plan, t), racketSnap: racketSnap(plan, t),
                 opponent: opponentPosition(plan, t), pose: pose(plan, t))
    }

    static func phase(_ plan: RepPlan, _ t: Double) -> RepFrame.Phase {
        if t < 0 { return .waiting }
        if t < plan.contactOffset { return .outgoing }
        if t < plan.landingOffset { return .returning }
        return .landed
    }

    public static func shuttle(_ plan: RepPlan, _ t: Double) -> Vec3? {
        let c = plan.contactOffset
        if t < 0 { return nil }
        if t < c {
            let k = plan.opponentZone.depth == .front ? 1.15 : 1.35
            return arc(from: hitPoint(plan), to: contactPoint(plan), apex: outgoingApex(plan),
                       u: decelerate(t / c, k))
        }
        let contact = contactPoint(plan)
        let s = (t - c) / plan.returnDuration
        if s >= 1 { return landingPoint(plan) }
        let k: Double = (plan.stroke == .smash || plan.stroke == .drive) ? 1.15 : 1.4
        let apex = plan.stroke.returnApex(from: plan.opponentZone.depth, contactHeight: contact.z)
        return arc(from: contact, to: landingPoint(plan), apex: apex, u: decelerate(s, k))
    }

    static func racketSnap(_ plan: RepPlan, _ t: Double) -> Double {
        let c = plan.contactOffset
        if t < 0 { return 0 }
        if t < c { return smoothstep((t / c - 0.8) / 0.2) }
        let s = (t - c) / plan.returnDuration
        return 1 - smoothstep(s / 0.18)
    }

    public static func opponentPosition(_ plan: RepPlan, _ t: Double) -> Vec2 {
        let base = Court.opponentBase
        let spot = Court.opponentSpot(plan.opponentZone)
        let c = plan.contactOffset
        let moveStart = 0.1
        let moveEnd = max(moveStart + 0.1, c - 0.12)
        if t < moveStart { return base }
        if t < moveEnd { return lerp(base, spot, smoothstep((t - moveStart) / (moveEnd - moveStart))) }
        let recoverStart = c + 0.35, recoverEnd = c + 1.2
        if t < recoverStart { return spot }
        if t < recoverEnd { return lerp(spot, base, smoothstep((t - recoverStart) / (recoverEnd - recoverStart))) }
        return base
    }

    /// Timeline (c = contact, P = prep, S = swing):
    ///   ready  -> [c-P, c-S] backswing to cocked -> [c-S, c] accelerating swing to contact
    ///   -> [c, c+0.25] follow-through -> [c+0.25, c+0.8] recover to ready.
    public static func pose(_ plan: RepPlan, _ t: Double) -> OpponentPose {
        let keys = StrokeKeyPoses.of(plan.stroke, from: plan.opponentZone.depth)
        let cocked = keys.cocked.amplified(plan.prepAmplitude)
        let c = plan.contactOffset
        let prepStart = c - plan.prepDuration
        let swingStart = c - plan.swingDuration
        let ready = OpponentPose.ready

        if t < prepStart { return ready }
        if t < swingStart {
            return .lerp(ready, cocked, smoothstep((t - prepStart) / (swingStart - prepStart)))
        }
        if t < c { return .lerp(cocked, keys.contact, easeIn((t - swingStart) / (c - swingStart))) }
        if t < c + 0.25 { return .lerp(keys.contact, keys.follow, easeOut((t - c) / 0.25)) }
        if t < c + 0.8 { return .lerp(keys.follow, ready, smoothstep((t - c - 0.25) / 0.55)) }
        return ready
    }
}
