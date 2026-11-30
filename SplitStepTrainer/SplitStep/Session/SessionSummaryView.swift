import SplitStepCore
import SwiftUI

struct SessionSummaryView: View {
    let results: [RepResult]
    let settings: TrainingSettings
    let onDone: () -> Void
    let onAgain: () -> Void

    var body: some View {
        let stats = SessionStats(results: results)
        NavigationStack {
            List {
                Section("Session") {
                    row("Reps", "\(stats.totalReps) (\(stats.missedReps) missed)")
                    row("Perfect", Fmt.pct(stats.perfectRate))
                    row("Mean error", Fmt.ms(stats.meanErrorMs))
                    row("Consistency (std dev)", Fmt.msUnsigned(stats.stdDevMs))
                    row("Early / late", "\(stats.earlySideCount) / \(stats.lateSideCount)")
                    row("Level", settings.difficulty.displayName)
                }

                let strokes = SessionStats.byStroke(results)
                if !strokes.isEmpty {
                    Section("By stroke") {
                        ForEach(strokes) { item in
                            HStack {
                                Text(item.stroke.displayName).bold()
                                Spacer()
                                Text("\(Fmt.pct(item.stats.perfectRate)) perfect · mean \(Fmt.ms(item.stats.meanErrorMs))")
                                    .foregroundStyle(.secondary)
                                    .monospacedDigit()
                            }
                        }
                    }
                }

                Section("Reps") {
                    ForEach(results) { r in
                        HStack {
                            Circle().fill(r.grade.color).frame(width: 12, height: 12)
                            Text("#\(r.index + 1)").monospacedDigit().frame(width: 44, alignment: .leading)
                            Text(r.stroke.displayName)
                            Text(r.returnZone.displayName).foregroundStyle(.secondary)
                            Spacer()
                            Text(r.grade == .missed ? "missed" : r.errorText)
                                .monospacedDigit()
                                .foregroundStyle(r.grade.color)
                        }
                    }
                }
            }
            .navigationTitle("Session summary")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Done", action: onDone) }
                ToolbarItem(placement: .confirmationAction) { Button("Again", action: onAgain) }
            }
        }
    }

    private func row(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label)
            Spacer()
            Text(value).bold().monospacedDigit()
        }
    }
}
