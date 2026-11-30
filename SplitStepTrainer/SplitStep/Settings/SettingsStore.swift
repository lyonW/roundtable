import Foundation
import Observation
import SplitStepCore
import UIKit

/// Per-device settings, persisted as JSON in UserDefaults.
@MainActor
@Observable
final class SettingsStore {
    private static let key = "trainingSettings.v1"

    var settings: TrainingSettings {
        didSet { save() }
    }

    init() {
        if let data = UserDefaults.standard.data(forKey: Self.key),
           let decoded = try? JSONDecoder().decode(TrainingSettings.self, from: data) {
            settings = decoded.sanitized()
        } else {
            var s = TrainingSettings()
            // Zone announcements help when the phone is the only device (screen not visible);
            // on a courtside iPad they would give away the read.
            s.announceZones = UIDevice.current.userInterfaceIdiom == .phone
            settings = s
        }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(settings) {
            UserDefaults.standard.set(data, forKey: Self.key)
        }
    }
}
