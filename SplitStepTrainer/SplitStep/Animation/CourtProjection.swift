import CoreGraphics
import SplitStepCore

/// Pinhole camera standing behind the player's baseline, looking down the court.
struct CourtProjection {
    static let cameraY = -9.5    // metres behind the player's baseline
    static let cameraZ = 6.5     // metres above the floor
    /// Fraction of focal length kept free above the horizon (high clears rise above it).
    private static let topExtent: CGFloat = 0.09

    let size: CGSize
    let focal: CGFloat
    let centerX: CGFloat
    let horizonY: CGFloat

    var isValid: Bool { size.width > 1 && size.height > 1 }

    init(size: CGSize) {
        self.size = size
        let nearDepth = CGFloat(0 - Self.cameraY)
        let bottomExtent = CGFloat(Self.cameraZ) / nearDepth   // near baseline below horizon / focal
        let fitWidth = 0.46 * size.width * nearDepth / CGFloat(Court.halfWidth)
        let fitHeight = 0.94 * size.height / (Self.topExtent + bottomExtent)
        focal = max(1, min(fitWidth, fitHeight))
        centerX = size.width / 2
        horizonY = (size.height - focal * (Self.topExtent + bottomExtent)) / 2 + focal * Self.topExtent
    }

    func project(_ v: Vec3) -> CGPoint {
        let d = CGFloat(max(0.5, v.y - Self.cameraY))
        return CGPoint(x: centerX + focal * CGFloat(v.x) / d,
                       y: horizonY + focal * CGFloat(Self.cameraZ - v.z) / d)
    }

    func project(x: Double, y: Double, z: Double = 0) -> CGPoint {
        project(Vec3(x: x, y: y, z: z))
    }

    func pixelsPerMeter(atY y: Double) -> CGFloat {
        focal / CGFloat(max(0.5, y - Self.cameraY))
    }
}
