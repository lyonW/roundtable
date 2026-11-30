import QuartzCore
import SplitStepCore
import SwiftUI
import UIKit

/// Court renderer + tap/keyboard input.
///
/// Why Core Animation layers driven by our own CADisplayLink instead of SpriteKit/TimelineView:
/// neither of those exposes the display link's `targetTimestamp`, and the contact timestamp must
/// be the time the contact frame is *presented*. Here each frame's state is computed for exactly
/// `targetTimestamp`, so the frame that shows contact is, by construction, stamped with its own
/// presentation time.
final class CourtRendererView: UIView {
    private let engine: SessionEngine
    private var displayLink: CADisplayLink?
    private var projection = CourtProjection(size: .zero)

    private let surfaceLayer = CAShapeLayer()
    private let zoneGridLayer = CAShapeLayer()
    private let zoneHighlightLayer = CAShapeLayer()
    private let linesLayer = CAShapeLayer()
    private let opponentBodyLayer = CAShapeLayer()
    private let opponentHeadLayer = CAShapeLayer()
    private let racketLayer = CAShapeLayer()
    private let netLayer = CAShapeLayer()
    private let shadowLayer = CAShapeLayer()
    private let shuttleLayer = CAShapeLayer()
    private let flashRingLayer = CAShapeLayer()
    private let screenFlashLayer = CALayer()

    private enum Palette {
        static let background = UIColor(red: 0.04, green: 0.08, blue: 0.13, alpha: 1)
        static let surface = UIColor(red: 0.10, green: 0.40, blue: 0.29, alpha: 1)
        static let line = UIColor(white: 0.95, alpha: 0.9)
        static let opponent = UIColor(red: 1.0, green: 0.84, blue: 0.25, alpha: 1)
        static let racket = UIColor(white: 0.97, alpha: 1)
        static let shuttle = UIColor.white
        static let flash = UIColor(red: 1.0, green: 1.0, blue: 0.85, alpha: 1)
        static let zone = UIColor(red: 0.30, green: 0.75, blue: 1.0, alpha: 1)
    }

    init(engine: SessionEngine) {
        self.engine = engine
        super.init(frame: .zero)
        backgroundColor = Palette.background
        isMultipleTouchEnabled = false
        setUpLayers()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    // MARK: - Lifecycle

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil {
            startDisplayLink()
            becomeFirstResponder()
        } else {
            displayLink?.invalidate()
            displayLink = nil
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        projection = CourtProjection(size: bounds.size)
        screenFlashLayer.frame = bounds
        rebuildStaticLayers()
    }

    private func startDisplayLink() {
        guard displayLink == nil else { return }
        let link = CADisplayLink(target: DisplayLinkProxy(self), selector: #selector(DisplayLinkProxy.step(_:)))
        // Ask for ProMotion's 120 Hz; 60 Hz devices clamp to 60. Info.plist sets
        // CADisableMinimumFrameDurationOnPhone so iPhones are allowed above 60 Hz.
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
        link.add(to: .main, forMode: .common)
        displayLink = link
    }

    fileprivate func step(_ link: CADisplayLink) {
        let target = link.targetTimestamp
        let duration = max(0.001, link.targetTimestamp - link.timestamp)
        let snapshot = engine.tick(target: target, frameDuration: duration)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        render(snapshot)
        CATransaction.commit()
    }

    // MARK: - Input (tap fallback)

    override var canBecomeFirstResponder: Bool { true }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        // UITouch.timestamp is on the uptime clock: the time the touch happened, not when we got it.
        for touch in touches {
            engine.registerLanding(LandingEvent(time: touch.timestamp, source: .tap))
        }
    }

    override func pressesBegan(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        // Any hardware key (e.g. the Mac keyboard in Simulator) counts as a landing.
        var handled = false
        for press in presses where press.key != nil {
            engine.registerLanding(LandingEvent(time: press.timestamp, source: .tap))
            handled = true
        }
        if !handled { super.pressesBegan(presses, with: event) }
    }

    // MARK: - Layers

    private func setUpLayers() {
        surfaceLayer.fillColor = Palette.surface.cgColor

        zoneGridLayer.strokeColor = UIColor(white: 1, alpha: 0.18).cgColor
        zoneGridLayer.fillColor = nil
        zoneGridLayer.lineWidth = 1.5
        zoneGridLayer.lineDashPattern = [6, 6]

        zoneHighlightLayer.strokeColor = Palette.zone.cgColor
        zoneHighlightLayer.lineWidth = 3

        linesLayer.strokeColor = Palette.line.cgColor
        linesLayer.fillColor = nil
        linesLayer.lineWidth = 2

        opponentBodyLayer.strokeColor = Palette.opponent.cgColor
        opponentBodyLayer.fillColor = nil
        opponentBodyLayer.lineCap = .round
        opponentBodyLayer.lineJoin = .round
        opponentHeadLayer.fillColor = Palette.opponent.cgColor

        racketLayer.strokeColor = Palette.racket.cgColor
        racketLayer.fillColor = nil
        racketLayer.lineCap = .round

        netLayer.fillColor = UIColor(white: 1, alpha: 0.10).cgColor
        netLayer.strokeColor = UIColor(white: 1, alpha: 0.85).cgColor
        netLayer.lineWidth = 3

        shadowLayer.fillColor = UIColor(white: 0, alpha: 0.35).cgColor
        shuttleLayer.fillColor = Palette.shuttle.cgColor
        shuttleLayer.strokeColor = UIColor(white: 0, alpha: 0.4).cgColor
        shuttleLayer.lineWidth = 1

        flashRingLayer.strokeColor = Palette.flash.cgColor
        flashRingLayer.fillColor = nil

        screenFlashLayer.backgroundColor = Palette.flash.cgColor
        screenFlashLayer.opacity = 0

        for l in [surfaceLayer, zoneGridLayer, zoneHighlightLayer, linesLayer, opponentBodyLayer,
                  opponentHeadLayer, racketLayer, netLayer, shadowLayer, shuttleLayer, flashRingLayer,
                  screenFlashLayer] {
            layer.addSublayer(l)
        }
    }

    private func rebuildStaticLayers() {
        guard projection.isValid else { return }
        let p = projection
        let hw = Court.halfWidth, L = Court.length

        surfaceLayer.path = quad(p, x0: -hw - 0.6, x1: hw + 0.6, y0: -0.6, y1: L + 0.6)

        let lines = CGMutablePath()
        func seg(_ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double) {
            lines.move(to: p.project(x: x0, y: y0))
            lines.addLine(to: p.project(x: x1, y: y1))
        }
        for y in [0, Court.doublesLongServiceFromBack, Court.netY - Court.shortServiceFromNet,
                  Court.netY + Court.shortServiceFromNet, L - Court.doublesLongServiceFromBack, L] {
            seg(-hw, y, hw, y)
        }
        for x in [-hw, -Court.singlesHalfWidth, Court.singlesHalfWidth, hw] { seg(x, 0, x, L) }
        seg(0, 0, 0, Court.netY - Court.shortServiceFromNet)
        seg(0, Court.netY + Court.shortServiceFromNet, 0, L)
        linesLayer.path = lines

        // 6 target zones on the player's half.
        let grid = CGMutablePath()
        let band = Court.netY / 3
        for y in [band, 2 * band] {
            grid.move(to: p.project(x: -hw, y: y)); grid.addLine(to: p.project(x: hw, y: y))
        }
        grid.move(to: p.project(x: 0, y: Court.netY - Court.shortServiceFromNet))
        grid.addLine(to: p.project(x: 0, y: Court.netY))
        zoneGridLayer.path = grid

        let net = CGMutablePath()
        let bl = p.project(x: -hw - 0.1, y: Court.netY, z: 0), br = p.project(x: hw + 0.1, y: Court.netY, z: 0)
        let tl = p.project(x: -hw - 0.1, y: Court.netY, z: Court.netHeight)
        let tr = p.project(x: hw + 0.1, y: Court.netY, z: Court.netHeight)
        net.move(to: bl); net.addLine(to: tl); net.addLine(to: tr); net.addLine(to: br)
        netLayer.path = net

        let ringWidth = max(3, p.pixelsPerMeter(atY: 10) * 0.12)
        flashRingLayer.lineWidth = ringWidth
    }

    private func quad(_ p: CourtProjection, x0: Double, x1: Double, y0: Double, y1: Double) -> CGPath {
        let path = CGMutablePath()
        path.move(to: p.project(x: x0, y: y0))
        path.addLine(to: p.project(x: x1, y: y0))
        path.addLine(to: p.project(x: x1, y: y1))
        path.addLine(to: p.project(x: x0, y: y1))
        path.closeSubpath()
        return path
    }

    // MARK: - Per-frame

    private func render(_ s: RenderSnapshot) {
        let p = projection
        guard p.isValid else { return }

        // Opponent
        let pose = s.frame?.pose ?? .ready
        let ground = s.frame?.opponent ?? Court.opponentBase
        let fig = OpponentFigure.build(pose: pose, ground: ground, projection: p)
        opponentBodyLayer.path = fig.body
        opponentBodyLayer.lineWidth = fig.bodyLineWidth
        opponentHeadLayer.path = fig.head
        racketLayer.path = fig.racket
        racketLayer.lineWidth = fig.racketLineWidth
        let flashing = s.contactFlash > 0.5
        let bodyColor = flashing ? Palette.flash : Palette.opponent
        opponentBodyLayer.strokeColor = bodyColor.cgColor
        opponentHeadLayer.fillColor = bodyColor.cgColor

        // Shuttle (+ ground shadow so height is readable)
        if let frame = s.frame, let sh = frame.shuttle {
            var pt = p.project(sh)
            let snap = CGFloat(frame.racketSnap)
            if snap > 0 {
                pt = CGPoint(x: pt.x + (fig.racketHeadCenter.x - pt.x) * snap,
                             y: pt.y + (fig.racketHeadCenter.y - pt.y) * snap)
            }
            let r = max(6, CGFloat(0.09) * p.pixelsPerMeter(atY: sh.y) * 1.8)
            shuttleLayer.path = CGPath(ellipseIn: CGRect(x: pt.x - r, y: pt.y - r, width: 2 * r, height: 2 * r),
                                       transform: nil)
            let g = p.project(x: sh.x, y: sh.y, z: 0)
            shadowLayer.path = CGPath(ellipseIn: CGRect(x: g.x - r * 1.2, y: g.y - r * 0.4,
                                                        width: r * 2.4, height: r * 0.8), transform: nil)
            shuttleLayer.isHidden = false
            shadowLayer.isHidden = false
        } else {
            shuttleLayer.isHidden = true
            shadowLayer.isHidden = true
        }

        // Contact flash: ring at the racket head + brief whole-screen flash.
        if s.contactFlash > 0 {
            let f = CGFloat(s.contactFlash)
            let radius = fig.height * (0.12 + 0.35 * (1 - f))
            let c = fig.racketHeadCenter
            flashRingLayer.path = CGPath(ellipseIn: CGRect(x: c.x - radius, y: c.y - radius,
                                                           width: 2 * radius, height: 2 * radius), transform: nil)
            flashRingLayer.opacity = Float(f)
            flashRingLayer.isHidden = false
            screenFlashLayer.opacity = Float(0.35 * f * f)
        } else {
            flashRingLayer.isHidden = true
            screenFlashLayer.opacity = 0
        }

        // Landing zone
        if let zone = s.zone, s.zoneHighlight > 0 {
            let b = Court.zoneBounds(zone)
            zoneHighlightLayer.path = quad(p, x0: b.minX, x1: b.maxX, y0: b.minY, y1: b.maxY)
            zoneHighlightLayer.fillColor = Palette.zone.withAlphaComponent(0.55 * s.zoneHighlight).cgColor
            zoneHighlightLayer.isHidden = false
        } else {
            zoneHighlightLayer.isHidden = true
        }
    }
}

/// Breaks the CADisplayLink -> target retain cycle.
@MainActor
private final class DisplayLinkProxy: NSObject {
    weak var view: CourtRendererView?
    init(_ view: CourtRendererView) { self.view = view }

    @objc func step(_ link: CADisplayLink) {
        guard let view else {
            link.invalidate()
            return
        }
        view.step(link)
    }
}

struct CourtView: UIViewRepresentable {
    let engine: SessionEngine

    func makeUIView(context: Context) -> CourtRendererView { CourtRendererView(engine: engine) }
    func updateUIView(_ uiView: CourtRendererView, context: Context) {}
}
