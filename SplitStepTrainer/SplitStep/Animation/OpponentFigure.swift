import CoreGraphics
import Foundation
import SplitStepCore

/// Builds the opponent's stick-figure paths for a pose. Drawn larger than life
/// (`exaggeration`) so the preparation is readable from ~5 m away.
struct OpponentFigure {
    var body: CGPath
    var head: CGPath
    var racket: CGPath
    var racketHeadCenter: CGPoint
    var height: CGFloat
    var bodyLineWidth: CGFloat
    var racketLineWidth: CGFloat

    static func build(pose: OpponentPose, ground: Vec2, projection p: CourtProjection,
                      exaggeration: CGFloat = 2.0) -> OpponentFigure {
        let g = p.project(x: ground.x, y: ground.y)
        let h = 1.75 * p.pixelsPerMeter(atY: ground.y) * exaggeration
        let crouch = CGFloat(pose.crouch), lunge = CGFloat(pose.lunge), turn = CGFloat(pose.turn)

        let hip = CGPoint(x: g.x, y: g.y - h * 0.5 * (1 - 0.22 * crouch - 0.12 * lunge))
        let stance = h * (0.13 + 0.12 * lunge)
        // Racket side is screen-left; the racket leg lunges.
        let footRacket = CGPoint(x: g.x - stance * (1 + 0.5 * lunge), y: g.y)
        let footOther = CGPoint(x: g.x + stance, y: g.y)
        let kneeOut = h * (0.03 + 0.07 * crouch)
        let kneeRacket = CGPoint(x: (hip.x + footRacket.x) / 2 - kneeOut, y: (hip.y + footRacket.y) / 2)
        let kneeOther = CGPoint(x: (hip.x + footOther.x) / 2 + kneeOut, y: (hip.y + footOther.y) / 2)

        let neck = CGPoint(x: hip.x, y: hip.y - h * 0.31)
        let shoulderHalf = h * 0.13 * (1 - 0.55 * turn)
        let shoulderRacket = CGPoint(x: neck.x - shoulderHalf, y: neck.y + h * 0.02)
        let shoulderOther = CGPoint(x: neck.x + shoulderHalf, y: neck.y + h * 0.02)

        let armLength = h * 0.34
        let racketLength = h * 0.42

        /// Unit vector for a pose angle. `outward` is -1 for the racket side (screen-left), +1 otherwise.
        func direction(_ degrees: Double, outward: CGFloat) -> CGVector {
            let r = degrees * .pi / 180
            return CGVector(dx: outward * CGFloat(sin(r)), dy: -CGFloat(cos(r)))
        }
        func offset(_ pt: CGPoint, _ v: CGVector, _ len: CGFloat) -> CGPoint {
            CGPoint(x: pt.x + v.dx * len, y: pt.y + v.dy * len)
        }

        let armDir = direction(pose.arm, outward: -1)
        let hand = offset(shoulderRacket, armDir, armLength)
        let racketDir = direction(pose.racket, outward: -1)
        let handleEnd = offset(hand, racketDir, racketLength * 0.52)
        let headCenter = offset(hand, racketDir, racketLength * 0.76)
        let offHand = offset(shoulderOther, direction(pose.offArm, outward: 1), armLength * 0.85)

        let body = CGMutablePath()
        body.move(to: footRacket); body.addLine(to: kneeRacket); body.addLine(to: hip)
        body.addLine(to: kneeOther); body.addLine(to: footOther)
        body.move(to: hip); body.addLine(to: neck)
        body.move(to: shoulderRacket); body.addLine(to: shoulderOther)
        body.move(to: shoulderRacket); body.addLine(to: hand)
        body.move(to: shoulderOther); body.addLine(to: offHand)

        let headRadius = h * 0.075
        let headCenterPt = CGPoint(x: neck.x, y: neck.y - h * 0.035 - headRadius)
        let head = CGPath(ellipseIn: CGRect(x: headCenterPt.x - headRadius, y: headCenterPt.y - headRadius,
                                            width: headRadius * 2, height: headRadius * 2), transform: nil)

        let racket = CGMutablePath()
        racket.move(to: hand); racket.addLine(to: handleEnd)
        let rx = racketLength * 0.24, ry = racketLength * 0.17
        let angle = atan2(racketDir.dy, racketDir.dx)
        let t = CGAffineTransform(translationX: headCenter.x, y: headCenter.y).rotated(by: angle)
        racket.addEllipse(in: CGRect(x: -rx, y: -ry, width: rx * 2, height: ry * 2), transform: t)

        return OpponentFigure(body: body, head: head, racket: racket, racketHeadCenter: headCenter, height: h,
                              bodyLineWidth: max(3, h * 0.06), racketLineWidth: max(2, h * 0.024))
    }
}
