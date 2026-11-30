import Foundation
import Observation
import SplitStepCore

struct LandingEvent {
    enum Source { case tap, motion }
    /// Uptime seconds (same clock as CACurrentMediaTime / UITouch.timestamp / CMLogItem.timestamp).
    let time: TimeInterval
    let source: Source
}

/// Everything the renderer needs for one frame.
struct RenderSnapshot {
    var frame: RepFrame?
    /// 1 on the contact frame, decaying to 0.
    var contactFlash: Double = 0
    var zone: Zone?
    /// 0 = hidden, ~0.3 = shuttle in the air towards it, 1 = landed.
    var zoneHighlight: Double = 0
}

/// Drives a session. Advanced once per display frame by the renderer with that frame's
/// `targetTimestamp` (the time the frame will actually be on screen), so every timestamp the
/// engine records is a presentation time, not a scheduling time.
@MainActor
@Observable
final class SessionEngine: Identifiable {
    enum Phase: Equatable {
        case starting
        case countdown(Int)
        case running
        case finished
    }

    /// Which presentation of contact the landing is scored against.
    /// iPad / watching the screen: the frame that showed contact. Phone-only (screen not visible):
    /// the latency-compensated audio cue. They are scheduled to coincide; they differ only if a
    /// frame is dropped at the contact moment.
    enum ContactReference { case visual, audio }

    static let countdownSeconds = 3
    static let flashDuration = 0.18

    let id = UUID()
    let settings: TrainingSettings

    private(set) var phase: Phase = .starting
    /// 1-based number of the rep on screen (0 before the first hit).
    private(set) var repNumber = 0
    private(set) var results: [RepResult] = []
    /// Result of the last finished rep, shown during the rest.
    private(set) var feedback: RepResult?

    @ObservationIgnored private let reference: ContactReference
    @ObservationIgnored private let audio: AudioCueEngine
    @ObservationIgnored private var planner: RepPlanner<SystemRandomNumberGenerator>
    @ObservationIgnored private var current: ActiveRep?
    @ObservationIgnored private var previous: ActiveRep?
    @ObservationIgnored private var landings: [LandingEvent] = []
    @ObservationIgnored private var lastFrame: (target: TimeInterval, duration: TimeInterval)?
    @ObservationIgnored private var countdownEnd: TimeInterval = 0
    @ObservationIgnored private var finishAt: TimeInterval?

    private struct ActiveRep {
        var plan: RepPlan
        let number: Int
        /// Uptime of the player's hit (on the predicted vsync grid).
        let hitTime: TimeInterval
        /// Uptime contact is scheduled for (on the predicted vsync grid; audio is aimed here).
        let contactTime: TimeInterval
        /// targetTimestamp of the frame that actually showed contact.
        var presentedContact: TimeInterval?
        let scoreTime: TimeInterval
        var scored = false
    }

    init(settings: TrainingSettings, reference: ContactReference, audio: AudioCueEngine = .shared) {
        let s = settings.sanitized()
        self.settings = s
        self.reference = reference
        self.audio = audio
        self.planner = RepPlanner(settings: s, rng: SystemRandomNumberGenerator())
        audio.latencyTrim = s.audioLatencyTrimMs / 1000
    }

    // MARK: - Input

    func registerLanding(_ event: LandingEvent) {
        switch phase {
        case .countdown, .running: landings.append(event)
        case .starting, .finished: break
        }
    }

    func stop() {
        guard phase != .finished else { return }
        finishAt = nil
        phase = .finished
        audio.cancelAll()
    }

    // MARK: - Frame loop

    /// Call once per display frame, before drawing it.
    /// - Parameters:
    ///   - target: CADisplayLink.targetTimestamp — when this frame will be shown.
    ///   - frameDuration: targetTimestamp - timestamp for this frame.
    func tick(target: TimeInterval, frameDuration: TimeInterval) -> RenderSnapshot {
        lastFrame = (target: target, duration: frameDuration)
        switch phase {
        case .starting:
            beginCountdown(now: target)
        case .countdown(let shown):
            let remaining = countdownEnd - target
            if remaining <= frameDuration / 2 {
                phase = .running
                advance(target: target, frameDuration: frameDuration)
            } else {
                let n = Int(remaining.rounded(.up))
                if n != shown { phase = .countdown(n) }
            }
        case .running:
            advance(target: target, frameDuration: frameDuration)
        case .finished:
            break
        }
        return snapshot(at: target)
    }

    private func beginCountdown(now: TimeInterval) {
        audio.startIfNeeded()
        let start = snapToFrame(now + 0.3)          // leave headroom for audio output latency
        countdownEnd = start + Double(Self.countdownSeconds)
        for i in 0..<Self.countdownSeconds {
            audio.schedule(.countdown, presentedAt: start + Double(i))
        }
        phase = .countdown(Self.countdownSeconds)
        startRep(number: 1, hitAround: countdownEnd)
    }

    private func startRep(number: Int, hitAround requested: TimeInterval) {
        var plan = planner.plan(index: number - 1)
        let hit = snapToFrame(requested)
        let contact = snapToFrame(hit + plan.flightDuration)
        // Keep the choreography consistent with the frame-aligned contact.
        plan.flightDuration = contact - hit
        let acceptanceAfter = settings.windows.acceptanceWindowMs.upperBound / 1000
        let scoreTime = contact + max(acceptanceAfter, plan.returnDuration + 0.25)

        previous = current
        current = ActiveRep(plan: plan, number: number, hitTime: hit, contactTime: contact,
                            presentedContact: nil, scoreTime: scoreTime)

        audio.schedule(.myHit, presentedAt: hit)
        audio.schedule(plan.stroke == .smash ? .opponentSmash : .opponentHit, presentedAt: contact)
    }

    private func advance(target: TimeInterval, frameDuration: TimeInterval) {
        if let finishAt, target >= finishAt {
            self.finishAt = nil
            phase = .finished
            return
        }
        guard var rep = current else { return }

        if target >= rep.hitTime && repNumber != rep.number {
            repNumber = rep.number
            feedback = nil
        }

        // Stamp contact with the presentation time of the first frame that shows it.
        if rep.presentedContact == nil && target >= rep.contactTime - frameDuration / 2 {
            rep.presentedContact = target
            if settings.announceZones {
                audio.speak(rep.plan.returnZone.spokenName)
            }
        }

        if !rep.scored && target >= rep.scoreTime {
            rep.scored = true
            current = rep
            score(rep, now: target)
            return
        }
        current = rep
    }

    private func score(_ rep: ActiveRep, now: TimeInterval) {
        let contact: TimeInterval
        switch reference {
        case .visual: contact = rep.presentedContact ?? rep.contactTime
        case .audio: contact = rep.contactTime
        }
        let result = Scorer.score(index: rep.number - 1, plan: rep.plan, contactTime: contact,
                                  landings: landings.map(\.time), windows: settings.windows)
        landings.removeAll()
        results.append(result)
        feedback = result

        if results.count >= settings.repsPerSession {
            finishAt = now + max(1.5, settings.restSeconds)
        } else {
            startRep(number: rep.number + 1, hitAround: now + settings.restSeconds)
        }
    }

    // MARK: - Rendering

    private func snapshot(at t: TimeInterval) -> RenderSnapshot {
        var snap = RenderSnapshot()
        // Until the next rep's hit, keep showing the previous rep (shuttle on the floor,
        // opponent recovering) so nothing jumps during the rest.
        let shown: ActiveRep?
        if let c = current, t >= c.hitTime {
            shown = c
        } else {
            shown = previous
        }
        guard let rep = shown else { return snap }

        snap.frame = RepChoreography.frame(plan: rep.plan, t: t - rep.hitTime)
        if let pc = rep.presentedContact {
            let dt = t - pc
            if dt >= 0 && dt < Self.flashDuration { snap.contactFlash = 1 - dt / Self.flashDuration }
        }
        let sinceContact = t - rep.contactTime
        if sinceContact >= 0 {
            snap.zone = rep.plan.returnZone
            snap.zoneHighlight = sinceContact >= rep.plan.returnDuration ? 1 : 0.3
        }
        return snap
    }

    /// Round `t` up onto the display's frame grid, predicted from the latest frame.
    private func snapToFrame(_ t: TimeInterval) -> TimeInterval {
        guard let f = lastFrame, f.duration > 0 else { return t }
        let k = ((t - f.target) / f.duration).rounded(.up)
        return f.target + k * f.duration
    }
}
