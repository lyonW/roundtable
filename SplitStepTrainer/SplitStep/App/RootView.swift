import SplitStepCore
import SwiftUI

struct RootView: View {
    let store: SettingsStore
    @State private var session: SessionEngine?

    private var isPad: Bool { UIDevice.current.userInterfaceIdiom == .pad }

    var body: some View {
        NavigationStack {
            VStack(spacing: 28) {
                Spacer()
                Image(systemName: "figure.badminton")
                    .font(.system(size: isPad ? 120 : 80))
                    .foregroundStyle(.yellow)
                Text("Split Step")
                    .font(.system(size: isPad ? 64 : 40, weight: .heavy, design: .rounded))

                settingsSummary

                Button {
                    startSession()
                } label: {
                    Label("Start session", systemImage: "play.fill")
                        .font(.title2.bold())
                        .frame(maxWidth: 420)
                        .padding(.vertical, 8)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)

                Text("Single-device mode with tap input: tap anywhere (or press any key in Simulator) at the moment your split step lands.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 520)
                Spacer()
            }
            .padding()
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink {
                        SettingsView(store: store)
                    } label: {
                        Image(systemName: "gearshape")
                    }
                }
            }
        }
        .onAppear {
            #if DEBUG
            // Used by CI to start a session without touch input.
            if session == nil && ProcessInfo.processInfo.arguments.contains("-autostartSession") {
                startSession()
            }
            #endif
        }
        .fullScreenCover(item: $session) { engine in
            SessionView(engine: engine,
                        onClose: { session = nil },
                        onAgain: { session = makeEngine() })
        }
    }

    private var settingsSummary: some View {
        let s = store.settings
        return Text("\(s.difficulty.displayName) · \(s.repsPerSession) reps · \(s.restSeconds, specifier: "%.1f") s rest")
            .font(.headline)
            .foregroundStyle(.secondary)
    }

    private func startSession() {
        session = makeEngine()
    }

    private func makeEngine() -> SessionEngine {
        SessionEngine(settings: store.settings, reference: isPad ? .visual : .audio)
    }
}
