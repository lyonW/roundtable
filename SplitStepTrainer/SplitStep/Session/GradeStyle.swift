import SplitStepCore
import SwiftUI

extension Grade {
    var color: Color {
        switch self {
        case .perfect: return Color(red: 0.25, green: 0.85, blue: 0.40)
        case .early, .late: return Color(red: 1.0, green: 0.72, blue: 0.15)
        case .off: return Color(red: 0.95, green: 0.27, blue: 0.25)
        case .missed: return Color(white: 0.6)
        }
    }
}

extension RepResult {
    var errorText: String {
        guard let e = errorMs else { return "—" }
        return String(format: "%+.0f ms", e)
    }
}

enum Fmt {
    static func ms(_ v: Double?) -> String {
        guard let v else { return "—" }
        return String(format: "%+.0f ms", v)
    }

    static func msUnsigned(_ v: Double?) -> String {
        guard let v else { return "—" }
        return String(format: "%.0f ms", v)
    }

    static func pct(_ v: Double) -> String { String(format: "%.0f%%", v * 100) }
}
