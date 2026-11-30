import SplitStepCore
import SwiftUI

struct SettingsView: View {
    @Bindable var store: SettingsStore

    var body: some View {
        Form {
            Section {
                Picker("Level", selection: $store.settings.difficulty) {
                    ForEach(Difficulty.allCases) { Text($0.displayName).tag($0) }
                }
                .pickerStyle(.segmented)
                Text(store.settings.difficulty.summary)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } header: {
                Text("Difficulty")
            }

            Section("Session") {
                Stepper("Reps per session: \(store.settings.repsPerSession)",
                        value: $store.settings.repsPerSession,
                        in: TrainingSettings.repsRange, step: 5)
                VStack(alignment: .leading) {
                    Text("Rest between reps: \(store.settings.restSeconds, specifier: "%.1f") s")
                    Slider(value: $store.settings.restSeconds, in: TrainingSettings.restRange, step: 0.5)
                }
            }

            Section {
                ForEach(Stroke.allCases) { stroke in
                    Toggle(stroke.displayName, isOn: strokeBinding(stroke))
                }
            } header: {
                Text("Stroke mix")
            } footer: {
                Text("At least one stroke stays enabled.")
            }

            timingSection

            Section {
                Toggle("Announce landing zone", isOn: $store.settings.announceZones)
                Stepper("Extra audio latency: \(Int(store.settings.audioLatencyTrimMs)) ms",
                        value: $store.settings.audioLatencyTrimMs, in: -100...300, step: 5)
            } header: {
                Text("Audio")
            } footer: {
                Text("Reported output latency is compensated automatically. Use the extra latency only for Bluetooth speakers/headphones, which under-report it. Wired or built-in speaker is recommended.")
            }

            Section {
                Button("Reset to defaults", role: .destructive) {
                    var s = TrainingSettings()
                    s.announceZones = store.settings.announceZones
                    store.settings = s
                }
            }
        }
        .navigationTitle("Settings")
    }

    private var timingSection: some View {
        let w = store.settings.windows
        return Section {
            Stepper("Early limit: \(Int(w.earlyLimitMs)) ms",
                    value: $store.settings.windows.earlyLimitMs, in: -500...w.perfectEarlyMs, step: 10)
            Stepper("Perfect from: \(Int(w.perfectEarlyMs)) ms",
                    value: $store.settings.windows.perfectEarlyMs, in: w.earlyLimitMs...0, step: 10)
            Stepper("Perfect to: +\(Int(w.perfectLateMs)) ms",
                    value: $store.settings.windows.perfectLateMs, in: 10...w.lateLimitMs, step: 10)
            Stepper("Late limit: +\(Int(w.lateLimitMs)) ms",
                    value: $store.settings.windows.lateLimitMs, in: w.perfectLateMs...500, step: 10)
            Button("Reset timing windows") { store.settings.windows = .default }
        } header: {
            Text("Timing windows")
        } footer: {
            Text("Error = landing − opponent contact. Green: perfect. Amber: early/late. Red: outside. No landing detected = missed.")
        }
    }

    private func strokeBinding(_ stroke: Stroke) -> Binding<Bool> {
        Binding(
            get: { store.settings.enabledStrokes.contains(stroke) },
            set: { on in
                if on {
                    store.settings.enabledStrokes.insert(stroke)
                } else if store.settings.enabledStrokes.count > 1 {
                    store.settings.enabledStrokes.remove(stroke)
                }
            }
        )
    }
}
