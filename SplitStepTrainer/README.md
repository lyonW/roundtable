# Split Step Trainer (iOS / iPadOS, SwiftUI, iOS 17+)

Trains badminton split-step timing: the opponent is shown on screen, you split-step, and the app
scores `landing − opponent contact` in milliseconds.

**Status: build step 1 of 4** — core loop, tap fallback, scoring, single device (Simulator OK).

## Open & run

Requires Xcode 16 or newer (the project uses folder-synchronised groups).

1. Edit `Config/Signing.xcconfig`: set `BUNDLE_ID_PREFIX` to something unique (e.g. `com.yourname`).
   Optionally set `DEVELOPMENT_TEAM`, or pick your Personal Team in *Signing & Capabilities*.
2. Open `SplitStep.xcodeproj`, choose the `SplitStep` scheme and an iPad or iPhone simulator, Run.

Free Personal Team signing works: no paid capabilities are used (Multipeer, CoreMotion and local
network need only Info.plist usage strings). Personal Team builds expire after 7 days on device.
For TestFlight later: change the team to a paid one; nothing else changes (icon, version,
`ITSAppUsesNonExemptEncryption` are already set).

## Unit tests

Platform-free logic lives in the local Swift package `SplitStepCore/` (scoring, stats, rep
planning, choreography; later the clock-offset math and landing detector).

```sh
cd SplitStepCore && swift test
```

Or in Xcode select the `SplitStepCore` scheme and press ⌘U.

## CI

`.github/workflows/splitstep-ios.yml` runs on every push touching `SplitStepTrainer/` (macOS
runner, latest Xcode): core unit tests, Simulator build, then launches the app on an iPad and
an iPhone simulator with the debug-only `-autostartSession` flag and screenshots a session.
Screenshots are in the run's `splitstep-results` artifact.

## Testing step 1

- Start session → 3-2-1 countdown → reps run automatically. Tap anywhere (Simulator: click, or
  press any key) at the moment your split step would land. Hold the stop button 1 s to end early.
- Feedback after each rep: signed error, grade colour, stroke and landing zone. Summary at the end.
- Settings: difficulty, reps, rest (1–4 s), stroke mix, timing windows, audio latency trim,
  zone announcements.

Tap timing uses `UITouch.timestamp` / `UIPress.timestamp` (event time, uptime clock), so it is a
fair stand-in for a sensor event, but Simulator display/audio timing is not representative.
Judge real timing on hardware.

## How timing works

- One clock everywhere: uptime (`CACurrentMediaTime`, `UITouch.timestamp`, and later
  `CMLogItem.timestamp` all share it).
- Rendering: Core Animation layers updated from a `CADisplayLink` (120 Hz on ProMotion). Each frame
  is computed for `targetTimestamp`; the first frame showing contact records its `targetTimestamp`
  as the presented contact time.
- Contact is scheduled on the predicted vsync grid, and the contact sound is scheduled on
  `AVAudioPlayerNode` at host time `contact − outputLatency − trim`, so picture and sound coincide.
- Scored against the presented frame on iPad, against the audio cue on iPhone (phone-only mode,
  screen not visible).
- The landing used is the first one inside the acceptance window (default −400…+500 ms). None →
  **missed**; nothing is interpolated.

## Layout

```
SplitStep/                 app target (synchronised folder)
  App/                     entry point, home screen
  Animation/               court projection, opponent figure, CADisplayLink renderer + tap input
  Audio/                   AVAudioEngine cue scheduling (synthesised sounds, no assets)
  Session/                 session engine (state machine), HUD, summary
  Settings/                settings store (UserDefaults JSON) + form
SplitStepCore/             Swift package: Scoring, Training (planner), Choreography + tests
Config/                    Info.plist additions, signing xcconfig
```

Coming next: step 2 MotionDetection (CoreMotion, calibration, record/replay harness),
step 3 Sync (Multipeer + clock offset), step 4 deception, haptics, SwiftData stats + charts.
