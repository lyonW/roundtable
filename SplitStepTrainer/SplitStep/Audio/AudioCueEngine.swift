import AVFoundation
import QuartzCore

/// Low-latency cue playback scheduled against the uptime clock (CACurrentMediaTime base).
///
/// A cue scheduled "presented at T" is queued on the player node at host time
/// `T - outputLatency - trim`, so the sound leaves the speaker at ~T. `outputLatency` comes from
/// AVAudioSession (reliable for the built-in speaker and wired output; Bluetooth routes often
/// under-report, which is what the user-adjustable trim is for).
final class AudioCueEngine {
    enum Cue: CaseIterable {
        case myHit, opponentHit, opponentSmash, countdown
    }

    static let shared = AudioCueEngine()

    /// Additional latency the OS does not report, seconds. Positive => scheduled earlier.
    var latencyTrim: TimeInterval = 0

    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let speech = AVSpeechSynthesizer()
    private var buffers: [Cue: AVAudioPCMBuffer] = [:]
    private var configObserver: NSObjectProtocol?

    private init() {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try session.setPreferredIOBufferDuration(0.005)
            try session.setActive(true)
        } catch {
            print("AudioCueEngine: session setup failed: \(error)")
        }
        let sampleRate = session.sampleRate > 0 ? session.sampleRate : 48_000
        let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)
        for cue in Cue.allCases {
            buffers[cue] = Self.synthesize(cue, format: format)
        }
        configObserver = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main
        ) { [weak self] _ in
            self?.startIfNeeded()
        }
        startIfNeeded()
    }

    /// Latency between a buffer's host time and sound at the output, as reported by the OS.
    var reportedOutputLatency: TimeInterval { AVAudioSession.sharedInstance().outputLatency }

    func startIfNeeded() {
        if !engine.isRunning {
            do { try engine.start() } catch {
                print("AudioCueEngine: engine start failed: \(error)")
                return
            }
        }
        if !player.isPlaying { player.play() }
    }

    /// Schedule `cue` so that it is *heard* at uptime `t` (seconds, CACurrentMediaTime clock).
    /// Cues must be scheduled in chronological order.
    func schedule(_ cue: Cue, presentedAt t: TimeInterval) {
        guard let buffer = buffers[cue] else { return }
        startIfNeeded()
        let hostSeconds = max(0, t - reportedOutputLatency - latencyTrim)
        let when = AVAudioTime(hostTime: AVAudioTime.hostTime(forSeconds: hostSeconds))
        player.scheduleBuffer(buffer, at: when, options: [], completionHandler: nil)
    }

    /// Drop everything scheduled but not yet played.
    func cancelAll() {
        player.stop()
        speech.stopSpeaking(at: .immediate)
        if engine.isRunning { player.play() }
    }

    func speak(_ text: String) {
        let utterance = AVSpeechUtterance(string: text)
        utterance.rate = 0.56
        utterance.volume = 1.0
        speech.speak(utterance)
    }

    // MARK: - Synthesis (no audio assets; every cue has a sharp onset at sample 0)

    private static func synthesize(_ cue: Cue, format: AVAudioFormat) -> AVAudioPCMBuffer? {
        let sr = format.sampleRate
        let duration: Double = cue == .countdown ? 0.14 : 0.09
        let frameCount = AVAudioFrameCount(sr * duration)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount),
              let samples = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = frameCount
        var rng = SystemRandomNumberGenerator()
        for i in 0..<Int(frameCount) {
            let t = Double(i) / sr
            let noise = Double.random(in: -1...1, using: &rng)
            let s: Double
            switch cue {
            case .opponentHit:
                s = noise * exp(-t / 0.005) * 0.75 + sin(2 * .pi * 2600 * t) * exp(-t / 0.02) * 0.5
            case .opponentSmash:
                s = noise * exp(-t / 0.009) * 0.95 + sin(2 * .pi * 1900 * t) * exp(-t / 0.025) * 0.6
            case .myHit:
                s = noise * exp(-t / 0.004) * 0.3 + sin(2 * .pi * 1500 * t) * exp(-t / 0.015) * 0.28
            case .countdown:
                let env = min(1, t / 0.002) * min(1, (duration - t) / 0.02)
                s = sin(2 * .pi * 880 * t) * env * 0.5
            }
            samples[i] = Float(max(-1, min(1, s)))
        }
        return buffer
    }
}
