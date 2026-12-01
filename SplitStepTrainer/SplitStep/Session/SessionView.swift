import SplitStepCore
import SwiftUI

struct SessionView: View {
    let engine: SessionEngine
    let onClose: () -> Void
    let onAgain: () -> Void

    var body: some View {
        ZStack {
            CourtView(engine: engine)
                .ignoresSafeArea()

            SessionHUD(engine: engine)
                .allowsHitTesting(false)

            if engine.phase != .finished {
                // Bottom-trailing: keeps clear of the rep counter on narrow screens.
                VStack {
                    Spacer()
                    HStack {
                        Spacer()
                        HoldToStopButton { engine.stop() }
                    }
                }
                .padding()
            } else {
                SessionSummaryView(results: engine.results, settings: engine.settings,
                                   onDone: onClose, onAgain: onAgain)
                    .transition(.opacity)
            }
        }
        .statusBarHidden(true)
        .persistentSystemOverlays(.hidden)
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            engine.stop()
        }
    }
}

/// Long-press so a stray touch (or a tap-mode "landing") can't end the session.
struct HoldToStopButton: View {
    let action: () -> Void
    @State private var pressing = false

    var body: some View {
        Label("Hold to stop", systemImage: "stop.fill")
            .font(.headline)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .foregroundStyle(.white)
            .background(Capsule().fill(Color.black.opacity(pressing ? 0.85 : 0.45)))
            .overlay(Capsule().stroke(Color.white.opacity(0.3)))
            .onLongPressGesture(minimumDuration: 1.0, perform: action, onPressingChanged: { pressing = $0 })
    }
}

struct SessionHUD: View {
    let engine: SessionEngine

    private var isPad: Bool { UIDevice.current.userInterfaceIdiom == .pad }
    private var big: CGFloat { isPad ? 150 : 76 }

    var body: some View {
        VStack {
            HStack {
                Text(engine.repNumber > 0 ? "Rep \(engine.repNumber) / \(engine.settings.repsPerSession)" : "Get ready")
                Text(engine.settings.difficulty.displayName)
                    .foregroundStyle(.white.opacity(0.6))
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .font(.system(size: isPad ? 34 : 20, weight: .bold, design: .rounded))
            .foregroundStyle(.white)
            .padding(.horizontal, 24)
            .padding(.top, 16)

            Spacer()

            switch engine.phase {
            case .countdown(let n):
                Text("\(n)")
                    .font(.system(size: big * 1.4, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                    .shadow(radius: 12)
            case .running:
                if let r = engine.feedback {
                    FeedbackBadge(result: r, big: big)
                }
            case .starting, .finished:
                EmptyView()
            }

            Spacer()
        }
    }
}

struct FeedbackBadge: View {
    let result: RepResult
    let big: CGFloat

    var body: some View {
        VStack(spacing: 4) {
            Text(result.grade == .missed ? "MISSED" : result.errorText)
                .font(.system(size: big, weight: .heavy, design: .rounded))
                .monospacedDigit()
            if result.grade != .missed {
                Text(result.gradeLabel)
                    .font(.system(size: big * 0.38, weight: .bold, design: .rounded))
            }
            Text("\(result.stroke.displayName) → \(result.returnZone.displayName)")
                .font(.system(size: big * 0.2, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.8))
        }
        .foregroundStyle(result.grade.color)
        .padding(.horizontal, 40)
        .padding(.vertical, 20)
        .background(RoundedRectangle(cornerRadius: 28).fill(Color.black.opacity(0.55)))
    }
}
