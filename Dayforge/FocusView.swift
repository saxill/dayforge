import SwiftUI

struct FocusView: View {
    @EnvironmentObject private var app: AppState
    @ObservedObject var timer: FocusTimer
    @State private var showBrain = false
    @State private var showDurationSettings = false
    /// The dial's own length while it is being set. The new length is saved once the knob has settled, not on every step.
    @State private var dialSeconds = 25 * 60
    @State private var commitDial: Task<Void, Never>?

    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                header
                timerCard
                controls
                liveActivityControl
                BrainTrainingCard(action: { showBrain = true })
                statsCard
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 32)
        }
        .scrollIndicators(.hidden)
        .statusBarScrim()
        .background(Theme.background.ignoresSafeArea())
        .sheet(isPresented: $showBrain) {
            BrainTrainingSheet()
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
                .themedSheet()
        }
        .sheet(isPresented: $showDurationSettings) {
            FocusDurationSheet(timer: timer) { minutes in
                _ = app.setFocusDuration(minutes: minutes)
            }
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
                .themedSheet()
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("FOCUS")
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .tracking(1.2)
                .foregroundStyle(Theme.inkSoft)
            HStack(alignment: .center, spacing: 12) {
                Text("One thing, \(app.focusDurationMinutes) minutes")
                    .font(Theme.title(30))
                    .foregroundStyle(Theme.ink)
                Spacer(minLength: 0)
                Button {
                    showDurationSettings = true
                } label: {
                    Image(systemName: "gearshape.fill")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Theme.blue)
                        .padding(11)
                        .background(Theme.blue.opacity(0.13), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Focus timer settings")
                .accessibilityHint("Changes the focus duration")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 8)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    private var timerCard: some View {
        VStack(spacing: 18) {
            durationDial
                .frame(width: 270, height: 270)
        }
        .frame(maxWidth: .infinity)
        .dayCard(padding: 24)
    }

    /// The dial is the timer face in every state. Idle, drag the knob round the ring to set the session length, 5
    /// minutes a click, up to two hours. Once it is running, paused or done it shows the time left on the same
    /// ring. It only displays: the countdown itself still runs on the Focus timer, so the Live Activity, widgets
    /// and the Start, Pause and Reset buttons are unchanged and there is just one clock.
    private var durationDial: some View {
        let seconds = Binding<Int>(
            get: { timer.phase == .idle ? dialSeconds : timer.remaining },
            set: { if timer.phase == .idle { dialSeconds = $0 } }
        )
        return TimerDial(seconds: seconds, isRunning: .constant(false), step: 300, maxSeconds: 120 * 60, warningAt: 0,
                         lineWidth: 18, caption: timer.phase == .idle ? "Drag to set the time" : timer.statusText,
                         style: .init(fill: timer.phase == .finished ? Theme.moss : Theme.blue,
                                      knob: Theme.ink, text: Theme.ink, secondaryText: Theme.inkSoft))
            // Only settable while idle; otherwise a touch on the ring does nothing.
            .allowsHitTesting(timer.phase == .idle)
            .onAppear { dialSeconds = timer.totalSeconds }
            .onChange(of: timer.totalSeconds) { _, new in
                if timer.phase == .idle, new != dialSeconds { dialSeconds = new }
            }
            .onChange(of: dialSeconds) { _, new in
                commitDial?.cancel()
                commitDial = Task {
                    try? await Task.sleep(nanoseconds: 350_000_000)
                    guard !Task.isCancelled, new != timer.totalSeconds else { return }
                    _ = app.setFocusDuration(minutes: max(5, new / 60))
                }
            }
    }

    /// Saves a length that was dialled a moment ago and not yet saved, so Start never runs the old one.
    private func saveDialNow() {
        commitDial?.cancel()
        guard timer.phase == .idle, dialSeconds != timer.totalSeconds else { return }
        _ = app.setFocusDuration(minutes: max(5, dialSeconds / 60))
    }

    /// One control for every state, so it changes in place instead of swapping between different buttons:
    /// Start, then Pause, then Resume with End beside it (SwiftPieces "Split Button"). A finished session shows
    /// Go again with Reset beside it.
    private var controls: some View {
        SplitButton(isPaused: splitBinding, style: splitStyle) {
            timer.reset()
        }
        .frame(maxWidth: .infinity)
        .accessibilityHint(controlHint)
    }

    /// True while the side button is out: paused (End) or finished (Reset). The main button's tap does whatever the
    /// phase needs, so the binding only reports state.
    private var splitBinding: Binding<Bool> {
        Binding(
            get: { timer.phase == .paused || timer.phase == .finished },
            set: { _ in
                switch timer.phase {
                case .idle:
                    saveDialNow()
                    timer.start()
                case .running:
                    timer.pause()
                case .paused, .finished:
                    timer.start()
                }
            }
        )
    }

    private var splitStyle: SplitButtonStyle {
        switch timer.phase {
        case .idle:
            return .init(pause: "Start", pauseImage: "play.fill", label: Theme.ink, action: Theme.clay, ink: .white)
        case .running:
            return .init(pause: "Pause", pauseImage: "pause.fill", label: Theme.ink, action: Theme.clay, ink: .white)
        case .paused:
            return .init(resume: "Resume", finish: "End", resumeImage: "play.fill", finishImage: "stop.fill",
                         label: Theme.ink, action: Theme.clay, ink: .white)
        case .finished:
            return .init(resume: "Go again", finish: "Reset", resumeImage: "play.fill", finishImage: "arrow.counterclockwise",
                         label: Theme.ink, action: Theme.clay, ink: .white)
        }
    }

    private var controlHint: String {
        switch timer.phase {
        case .idle: return "Starts the \(app.focusDurationMinutes) minute countdown"
        case .running: return "Pauses the countdown"
        case .paused: return "Resumes the countdown"
        case .finished: return "Starts another session"
        }
    }

    private var liveActivityControl: some View {
        Group {
            if timer.phase != .idle {
                Button {
                    if app.focusLiveActivityVisible {
                        app.stopFocusLiveActivity()
                    } else {
                        app.showFocusLiveActivity()
                    }
                } label: {
                    Label(app.focusLiveActivityVisible ? "Stop Live Activity" : "Show on Lock Screen",
                          systemImage: app.focusLiveActivityVisible ? "stop.circle" : "lock.iphone")
                }
                .buttonStyle(SoftButtonStyle(tint: Theme.moss))
                .accessibilityHint(app.focusLiveActivityVisible
                                   ? "Stops showing this focus timer outside the app"
                                   : "Shows this focus timer outside the app")
            }

            if let error = app.focusLiveActivityError {
                Text(error)
                    .font(.system(size: 12, design: .rounded))
                    .foregroundStyle(Theme.clay)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private var statsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeader(title: "Today", trailing: "Focus stats")
            HStack(spacing: 12) {
                StatTile(value: "\(app.focusSessionsToday)", label: "Sessions", icon: "checkmark.circle.fill", accent: .moss)
                StatTile(value: "\(app.focusMinutesToday)", label: "Minutes", icon: "clock.fill", accent: .blue)
                StatTile(value: "\(app.focusStreakDays)", label: "Day streak", icon: "flame.fill", accent: .clay)
            }
        }
        .dayCard()
    }
}

struct StatTile: View {
    var value: String
    var label: String
    var icon: String
    var accent: Accent

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(accent.color)
            Text(value)
                .font(Theme.number(26))
                .foregroundStyle(Theme.ink)
                .contentTransition(.numericText())
            Text(label)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundStyle(Theme.inkSoft)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(accent.soft, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(value) \(label)")
    }
}
